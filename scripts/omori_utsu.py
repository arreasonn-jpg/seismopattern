"""
Omori-Utsu Aftershock Decay Module
====================================
Ogata (1983) MLE yaklasimiyla Omori-Utsu parametrelerini tahmin eder.

Model:
    lambda(t) = K / (t + c)^p

Referanslar:
    Utsu (1961)  - modified Omori law
    Ogata (1983) - MLE estimation
    Utsu et al. (1995) - review
"""

import logging
import math
from datetime import datetime, timezone
from typing import Optional

import numpy as np
from scipy.optimize import minimize

logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# Sabitler
# ---------------------------------------------------------------------------

# Dunyadan derlenmis p-degeri dagilimi (Utsu et al. 1995, Table 1)
# Subduction zonelari genelde dusuk p (0.9-1.0),
# transform / intraplate genelde yuksek p (1.1-1.3)
HISTORICAL_P_MEAN = 1.10
HISTORICAL_P_STD  = 0.20

# MLE icin parametre sinirlari
BOUNDS_K   = (1e-6, 1e6)
BOUNDS_C   = (1e-4, 10.0)   # gun cinsinden
BOUNDS_P   = (0.20,  3.0)

# Minimum event sayisi - altinda fit geri cevrilir
MIN_EVENTS = 8


# ---------------------------------------------------------------------------
# Temel Omori-Utsu fonksiyonlari
# ---------------------------------------------------------------------------

def omori_rate(t_days: float, K: float, c: float, p: float) -> float:
    """
    Belirli bir t anindaki artci deprem hizi (event/gun).

    Parameters
    ----------
    t_days : float  -- ana soktan itibaren gecen sure (gun, >= 0)
    K      : float  -- uretkenlk sabiti
    c      : float  -- erken-zaman duzeltme sabiti (gun)
    p      : float  -- sonimleme katsayisi

    Returns
    -------
    float -- anlık deprem hizi
    """
    if t_days < 0:
        raise ValueError(f"t_days negatif olamaz: {t_days}")
    return K / ((t_days + c) ** p)


def omori_integral(t0_days: float, t1_days: float,
                   K: float, c: float, p: float) -> float:
    """
    [t0, t1] araliginda beklenen toplam event sayisi.

    Integral:
        p != 1: K / (1-p) * [(t+c)^(1-p)] from t0 to t1
        p == 1: K * ln((t1+c) / (t0+c))

    Parameters
    ----------
    t0_days, t1_days : float -- gun (t0 < t1, ikisi de >= 0)

    Returns
    -------
    float -- beklenen event sayisi
    """
    if t0_days < 0 or t1_days < 0:
        raise ValueError("Zaman degerleri negatif olamaz.")
    if t0_days >= t1_days:
        raise ValueError(f"t0 ({t0_days}) < t1 ({t1_days}) olmali.")

    if abs(p - 1.0) < 1e-9:
        # p == 1 ozel durumu
        return K * math.log((t1_days + c) / (t0_days + c))

    exponent = 1.0 - p
    return (K / exponent) * (
        (t1_days + c) ** exponent - (t0_days + c) ** exponent
    )


# ---------------------------------------------------------------------------
# MLE core
# ---------------------------------------------------------------------------

def _neg_log_likelihood(params: np.ndarray, t: np.ndarray) -> float:
    """
    Omori-Utsu MLE icin negatif log-likelihood.

    L = sum_i log(lambda(t_i)) - integral_0^T lambda(t) dt

    Parameters
    ----------
    params : [log_K, log_c, log_p]  -- ic temsil (log-uzayda arama)
    t      : np.ndarray              -- olay zamanları (gun, sirali, > 0)

    Returns
    -------
    float -- -log L  (minimize edilecek)
    """
    log_K, log_c, log_p = params
    K = math.exp(log_K)
    c = math.exp(log_c)
    p = math.exp(log_p)

    # sum log(lambda(t_i))
    t_c = t + c
    if np.any(t_c <= 0):
        return 1e12

    sum_log_lambda = len(t) * math.log(K) - p * np.sum(np.log(t_c))

    # integral 0 -> T (T = gozlem penceresi sonu)
    T = float(t[-1])
    try:
        integral = omori_integral(0.0, T, K, c, p)
    except Exception:
        return 1e12

    if integral <= 0:
        return 1e12

    return -(sum_log_lambda - integral)


# ---------------------------------------------------------------------------
# Ana fit fonksiyonu
# ---------------------------------------------------------------------------

def fit_omori(
    events: list[dict],
    main_event_time: datetime,
    min_mag: float = 3.0,
    fit_window_days: float = 30.0,
) -> dict:
    """
    Omori-Utsu parametrelerini MLE ile tahmin eder.

    Parameters
    ----------
    events : list[dict]
        Her event icin en az:
            "time" : datetime (UTC, timezone-aware veya naive)
            "mag"  : float

    main_event_time : datetime
        Ana sogun UTC zamani (ref_date).

    min_mag : float
        Bu magnitudeun altindaki eventler filtrelenir.

    fit_window_days : float
        Ana soktan sonra ka gun analiz edilecek.

    Returns
    -------
    dict
        ok=True  -- fit basarili
        ok=False -- yetersiz veri veya numerik hata
    """

    # --- Zaman normalize et (UTC aware) ---
    if main_event_time.tzinfo is None:
        main_event_time = main_event_time.replace(tzinfo=timezone.utc)

    # --- Filtreleme ---
    t_list = []
    for ev in events:
        ev_time = ev.get("time")
        ev_mag  = ev.get("mag", 0.0)

        if ev_time is None or ev_mag is None:
            continue
        if ev_mag < min_mag:
            continue

        # timezone normalize
        if isinstance(ev_time, str):
            try:
                ev_time = datetime.fromisoformat(ev_time.replace("Z", "+00:00"))
            except ValueError:
                continue
        if ev_time.tzinfo is None:
            ev_time = ev_time.replace(tzinfo=timezone.utc)

        dt_days = (ev_time - main_event_time).total_seconds() / 86400.0

        # sadece ana soktan SONRA gelen eventler (> 0.0001 gun = ~8.6 sn)
        if 1e-4 < dt_days <= fit_window_days:
            t_list.append(dt_days)

    n_events = len(t_list)

    if n_events < MIN_EVENTS:
        logger.warning(
            "Omori fit: yetersiz event (%d < %d). min_mag=%.1f window=%.0f gun",
            n_events, MIN_EVENTS, min_mag, fit_window_days
        )
        return {
            "ok": False,
            "reason": "insufficient_events",
            "n_events": n_events,
            "min_required": MIN_EVENTS,
            "main_event_time": main_event_time.isoformat(),
            "window_days": fit_window_days,
            "min_mag": min_mag,
        }

    t = np.sort(np.array(t_list, dtype=float))

    # --- Baslangi noktasi (moment-matching heuristic) ---
    T = float(t[-1])
    K0 = n_events * 0.1 / (T + 0.1)
    c0 = 0.05
    p0 = 1.0
    x0 = np.array([math.log(K0), math.log(c0), math.log(p0)])

    # --- Optimize et ---
    try:
        result = minimize(
            _neg_log_likelihood,
            x0,
            args=(t,),
            method="L-BFGS-B",
            bounds=[
                (math.log(BOUNDS_K[0]), math.log(BOUNDS_K[1])),
                (math.log(BOUNDS_C[0]), math.log(BOUNDS_C[1])),
                (math.log(BOUNDS_P[0]), math.log(BOUNDS_P[1])),
            ],
            options={"maxiter": 2000, "ftol": 1e-12},
        )
    except Exception as exc:
        logger.error("Omori MLE hatasi: %s", exc)
        return {
            "ok": False,
            "reason": "optimization_error",
            "detail": str(exc),
            "n_events": n_events,
            "main_event_time": main_event_time.isoformat(),
        }

    if not result.success and result.fun > 1e6:
        logger.warning("Omori MLE yakinsamadi: %s", result.message)
        return {
            "ok": False,
            "reason": "convergence_failed",
            "detail": result.message,
            "n_events": n_events,
            "main_event_time": main_event_time.isoformat(),
        }

    log_K_hat, log_c_hat, log_p_hat = result.x
    K_hat = math.exp(log_K_hat)
    c_hat = math.exp(log_c_hat)
    p_hat = math.exp(log_p_hat)

    log_lik = -float(result.fun)
    k_params = 3
    aic = 2 * k_params - 2 * log_lik
    bic = k_params * math.log(n_events) - 2 * log_lik

    # --- Beklenen sayilar ---
    def _safe_expected(t0, t1):
        try:
            return round(omori_integral(t0, t1, K_hat, c_hat, p_hat), 2)
        except Exception:
            return None

    t_now = T  # fit penceresinin sonunu "simdi" kabul et
    expected = {
        "next_1d":  _safe_expected(t_now, t_now + 1.0),
        "next_7d":  _safe_expected(t_now, t_now + 7.0),
        "next_30d": _safe_expected(t_now, t_now + 30.0),
    }

    # --- p-degeri sapma analizi ---
    z_score = (p_hat - HISTORICAL_P_MEAN) / HISTORICAL_P_STD
    if z_score < -1.5:
        p_status = "slower_decay_than_typical"
        p_interpretation = (
            "Artcilar beklenenden yavas sonimleniyor. "
            "Hetenojen gerilim veya sivi akisi olasiligi."
        )
    elif z_score > 1.5:
        p_status = "faster_decay_than_typical"
        p_interpretation = (
            "Artcilar beklenenden hizli sonimleniyor. "
            "Homojen katman veya dusuk stres transferi."
        )
    else:
        p_status = "normal"
        p_interpretation = "p-degeri tipik aralikta (0.9 - 1.3)."

    return {
        "ok": True,
        "n_events": n_events,
        "main_event_time": main_event_time.isoformat(),
        "window_days": fit_window_days,
        "min_mag": min_mag,
        "fit": {
            "K": round(K_hat, 6),
            "c": round(c_hat, 6),
            "p": round(p_hat, 6),
            "log_likelihood": round(log_lik, 4),
            "aic": round(aic, 4),
            "bic": round(bic, 4),
        },
        "expected": expected,
        "p_deviation": {
            "historical_mean": HISTORICAL_P_MEAN,
            "historical_std":  HISTORICAL_P_STD,
            "z_score": round(z_score, 4),
            "status": p_status,
            "interpretation": p_interpretation,
        },
        "diagnostics": {
            "t_min_days": round(float(t[0]), 6),
            "t_max_days": round(float(t[-1]), 6),
            "optimizer_success": result.success,
            "optimizer_message": result.message,
        },
    }


# ---------------------------------------------------------------------------
# Standalone test (python scripts/omori_utsu.py)
# ---------------------------------------------------------------------------

if __name__ == "__main__":
    import json

    logging.basicConfig(level=logging.INFO)

    print("=" * 60)
    print("Test 1: Sentetik artci katalogu (Omori p=1.1)")
    print("=" * 60)

    rng = np.random.default_rng(42)
    main_t = datetime(1999, 8, 17, 0, 1, 0, tzinfo=timezone.utc)

    # Gercekci artci zamanlari uret: yogunluk ~ 1/(t+0.05)^1.1
    n_syn = 120
    u = rng.uniform(0, 1, size=n_syn)
    p_true, c_true, T_win = 1.1, 0.05, 30.0
    exponent = 1.0 - p_true
    t_syn = ((c_true ** exponent + u * ((T_win + c_true) ** exponent
              - c_true ** exponent)) ** (1.0 / exponent)) - c_true
    t_syn = t_syn[(t_syn > 1e-4) & (t_syn < T_win)]

    from datetime import timedelta
    synthetic_events = [
        {"time": main_t + timedelta(days=float(dt)), "mag": 3.5}
        for dt in t_syn
    ]

    result = fit_omori(synthetic_events, main_t, min_mag=3.0, fit_window_days=30.0)
    print(json.dumps(result, indent=2, default=str))

    print()
    print("=" * 60)
    print("Test 2: Yetersiz event (< 8 event)")
    print("=" * 60)
    few_events = synthetic_events[:4]
    result2 = fit_omori(few_events, main_t, min_mag=3.0, fit_window_days=30.0)
    print(json.dumps(result2, indent=2, default=str))