#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
SeismoPattern - Kanonik Tahmin Pipeline'i
=========================================
Tek bir kisa vadeli skor pipeline'i. Hem quality-adjusted endpoint'i hem de
dual-risk / hazard katmanlari buradan gecer. Boylece ayni uygulama icinde
farkli kosullarda farkli algoritmalar calismasi (ve farkli skorlar uretmesi)
engellenir.

Pipeline sirasi:
  1. Feature extraction (hazir feature seti)
  2. Standard model inference (ham skor)
  3. Debiased model inference (magnitude-free)
  4. Kalibrasyon (isotonic / Platt), varsa
  5. Veri kalitesi + tektonik prior (ceza)
  6. Operasyonel risk donusumu

Kalibrasyon sirasi:
  Kalibrasyon, ceza uygulanmadan ONCE yapilir. Aksi halde kalibre edilmis
  olasiliga sabit ceza uygulamak olasilik kalibrasyonunu bozar. Ceza, kalibre
  olasilik uzerinden "operasyonel skor" uretir; bu skor bir olasilik degil,
  operasyonel gostergedir.

Model davranisi:
  Model yuklenemezse pipeline GECERSIZ doner (st_adjusted=None, level=None,
  confidence=None). Sifir skoru ve "DUSUK" risk URETILMEZ.
"""

from __future__ import annotations

import math
import numpy as np
import pandas as pd

PIPELINE_VERSION = "sp-pipeline-2026.12"

# Isotonic kalibrator acik degilse (varsayilan) bu bayrakla etkinlestirilir.
ENABLE_ISOTONIC_CALIBRATION = True

_HAS_PANDAS = True


# =========================================================
# EKSIK VERI YARDIMCILARI
# =========================================================

def is_missing(value):
    """None, NaN ve pandas NA degerlerini eksik olarak ele al."""
    if value is None:
        return True
    if value is pd.NA:
        return True
    try:
        return bool(pd.isna(value))
    except (TypeError, ValueError):
        return False


def _num(value, default=np.nan):
    """Eksik veri -> default, aksi halde float."""
    if is_missing(value):
        return default
    try:
        return float(value)
    except (TypeError, ValueError):
        return default


def _safe_diff(a, b):
    """Iki deger arasindaki fark; herhangi biri eksikse NaN."""
    if is_missing(a) or is_missing(b):
        return np.nan
    try:
        return float(a) - float(b)
    except (TypeError, ValueError):
        return np.nan


def add_derived_features(features):
    """
    Modelin bekledigi turetilmis feature'lari hesapla.
    Eksik degerler NaN olarak korunur; sessizce 0'a cevrilmez.
    """
    row = dict(features)

    c0 = _num(row.get("count_0_1y"), np.nan)
    c1 = _num(row.get("count_1_2y"), np.nan)
    c2 = _num(row.get("count_2_3y"), np.nan)

    if not (is_missing(c0) or is_missing(c2)):
        row["count_linear_trend"] = c0 - c2
    else:
        row.setdefault("count_linear_trend", np.nan)

    if not is_missing(c0):
        prev = 0.0
        ok = False
        if not is_missing(c1) and not is_missing(c2):
            prev = (c1 + c2) / 2.0
            ok = True
        elif not is_missing(c1):
            prev = c1
            ok = True
        row["count_accel_ratio"] = (
            c0 / (prev + 1e-6) if ok else np.nan
        )
    else:
        row.setdefault("count_accel_ratio", np.nan)

    row["b_drop_w3_w1"] = _safe_diff(row.get("w3_b_value"), row.get("w1_b_value"))
    row["spatial_focus_change"] = _safe_diff(
        row.get("w3_mean_dist_km"), row.get("w1_mean_dist_km"))
    row["depth_change_km"] = _safe_diff(
        row.get("w1_mean_depth_km"), row.get("w3_mean_depth_km"))

    return row


# =========================================================
# EKSTRAKTOR ARAYUZLERI (kayit/infer kaynagi)
# =========================================================

class NotFittedError(RuntimeError):
    pass


def extract_calibrated_features(model):
    """
    Bir CalibratedClassifierCV (veya Pipeline) nesnesinden kullandigi
    feature isimlerini cikar. Bulunamazsa NotFittedError.

    Not: Sadece PredictProba'tan bagimsiz, modelin .feature_names_in_ veya
    ilk estimator'un pipeline adimlarindan okunur.
    """
    estimators = []

    # CalibratedClassifierCV -> calibrated_classifiers_[i].estimator
    ccs = getattr(model, "calibrated_classifiers_", None)
    if ccs:
        for cc in ccs:
            est = getattr(cc, "estimator", None)
            if est is not None:
                estimators.append(est)

    # Pipeline adimi
    steps = getattr(model, "steps", None)
    if steps:
        for _, step in steps:
            estimators.append(step)

    # Dogrudan model
    estimators.append(model)

    for est in estimators:
        names = getattr(est, "feature_names_in_", None)
        if names is not None:
            return [str(n) for n in names]

    raise NotFittedError(
        "Kalibre modelin feature isimleri bulunamadi. "
        "output/calibrated_models/calibrated_features.json dosyasini uret."
    )


# =========================================================
# PIPELINE
# =========================================================

def evaluate_short_term(feats, meta, predict_standard, predict_debiased,
                        compute_quality_penalty, classify_tectonics,
                        compute_tectonic_penalty, calibrator=None,
                        lat=None, lon=None, lt_score=None):
    """
    Kanonik kisa vadeli skor pipeline'i.

    Girdiler:
      feats, meta            : veri katmani ciktilari
      predict_standard       : callable(row) -> float | None
      predict_debiased       : callable(row) -> float | None
      compute_quality_penalty: callable(meta, row) -> (penalty, level, reasons)
      classify_tectonics     : callable(lat, lon) -> str
      compute_tectonic_penalty: callable(cls, lt) -> (penalty, reason)
      calibrator             : callable(p) -> p (veya None)

    Donus:
      Gecersiz model / eksik veri durumunda:
        {valid: False, error: str, st_adjusted: None, one of compute statuses}
      Gecerli durumda:
        {valid: True, ... tum skorlar, calibration_applied, claim_scope}
    """
    if feats is None:
        return {
            "valid": False,
            "status": "OK_UNAVAILABLE",
            "error": "Feature seti yok: veri alinamadi.",
            "st_raw": None,
            "st_debiased": None,
            "st_adjusted": None,
            "st_adjusted_level": None,
            "confidence": None,
            "pipeline_version": PIPELINE_VERSION,
            "claim_scope": "none",
        }

    row = add_derived_features(feats)

    # 1) Standard model
    st_raw = predict_standard(row)

    # 2) Debiased model
    st_debiased = predict_debiased(row)

    # Debiased yok ise standarta duser; ikisi de yok ise ANALIZ GECERSIZ.
    base_score = st_debiased if st_debiased is not None else st_raw
    if base_score is None:
        return {
            "valid": False,
            "status": "MODEL_UNAVAILABLE",
            "error": "Model kullanilamiyor: ne standard ne debiased model yuklu.",
            "st_raw": None,
            "st_debiased": None,
            "st_adjusted": None,
            "st_adjusted_level": None,
            "confidence": None,
            "pipeline_version": PIPELINE_VERSION,
            "claim_scope": "none",
        }

    model_source = "debiased" if st_debiased is not None else "standard_fallback"

    # 3) Kalibrasyon (ceza ONCESI)
    calibration_applied = False
    base_calibrated = base_score
    if calibrator is not None and ENABLE_ISOTONIC_CALIBRATION:
        try:
            v = float(calibrator(base_score))
            if math.isnan(v) or math.isinf(v):
                raise ValueError("calibration produced NaN/inf")
            base_calibrated = min(1.0, max(0.0, v))
            calibration_applied = True
        except Exception:
            base_calibrated = base_score
            calibration_applied = False

    # 4) Veri kalitesi cezasi
    quality_penalty, quality_level, quality_reasons = compute_quality_penalty(
        meta or {}, row)

    # 5) Tektonik prior
    if lat is None or lon is None:
        tectonic_class = "UNKNOWN"
        tectonic_penalty, tectonic_reason = compute_tectonic_penalty(
            tectonic_class, lt_score)
    else:
        tectonic_class = classify_tectonics(lat, lon)
        tectonic_penalty, tectonic_reason = compute_tectonic_penalty(
            tectonic_class, lt_score)

    reasons = list(quality_reasons) + [tectonic_reason]

    # 6) Operasyonel risk donusumu
    total_penalty = quality_penalty + tectonic_penalty
    st_adjusted = max(0.0, round(base_calibrated - total_penalty, 4))

    # 7) Guven
    econ = confidence_level(quality_level, tectonic_penalty, calibration_applied)

    return {
        "valid": True,
        "status": "OK",
        "lat": lat,
        "lon": lon,
        "pipeline_version": PIPELINE_VERSION,
        "st_raw": round(float(st_raw), 4) if st_raw is not None else None,
        "st_debiased": round(float(st_debiased), 4) if st_debiased is not None else None,
        "st_base_calibrated": round(float(base_calibrated), 4),
        "st_adjusted": st_adjusted,
        "st_adjusted_level": risk_level(st_adjusted),
        "quality_penalty": round(float(quality_penalty), 4),
        "tectonic_penalty": round(float(tectonic_penalty), 4),
        "total_penalty": round(float(total_penalty), 4),
        "confidence": econ,
        "data_quality": quality_level,
        "tectonic_class": tectonic_class,
        "model_source": model_source,
        "calibration_applied": calibration_applied,
        "claim_scope": "model_implied_operational_indicator",
        "reasons": reasons,
    }


def confidence_level(quality_level, tectonic_penalty, calibration_applied):
    if quality_level == "YUKSEK" and tectonic_penalty < 0.05:
        conf = "YUKSEK"
    elif quality_level in ("COK_DUSUK",) or tectonic_penalty >= 0.15:
        conf = "DUSUK"
    else:
        conf = "ORTA"
    if not calibration_applied and conf == "YUKSEK":
        # Kalibrasyon yoksa "YUKSEK" guven verilmez; en fazla ORTA.
        conf = "ORTA"
    return conf


def risk_level(score):
    if score is None:
        return None
    if score >= 0.75:
        return "KRITIK"
    if score >= 0.60:
        return "YUKSEK"
    if score >= 0.45:
        return "ORTA"
    if score >= 0.30:
        return "DIKKAT"
    return "DUSUK"
