"""
P0 regression tests for SeismoPattern scientific/risk fixes.

Covers:
- 2.2 paired DeLong (covariance) + Holm-Bonferroni
- 2.3 ECE bin alignment (empty bins, last bin incl. 1.0)
- 2.4 canonical calibration-before-penalty pipeline
- 2.5 NaN-aware missing-data checks
- 2.6 model-unavailable -> ANALIZ GECERSIZ (no fake low risk)
-             hazard / combined gating
- 3.1 tectonic UNKNOWN instead of ACTIVE_BOUNDARY_GENERAL
"""

import numpy as np
import pytest

from statistical_validation import (
    fast_delong,
    delong_test,
    holm_bonferroni,
    compute_calibration_bins,
    expected_calibration_error,
)
from risk_pipeline import evaluate_short_term, is_missing
import quality_adjusted_risk as qar
from survival_hazard_model import compute_hazard_scores


# ---------------------------------------------------------------------------
# 2.2 paired DeLong
# ---------------------------------------------------------------------------

def test_fast_delong_uses_covariance():
    rng = np.random.RandomState(0)
    y = np.r_[np.ones(60), np.zeros(180)]
    p1 = np.clip(rng.rand(240) * 0.6 + y * 0.35, 0, 1)
    p2 = np.clip(rng.rand(240) * 0.6 + y * 0.30, 0, 1)

    aucs, cov, _, _ = fast_delong([p1, p2], y)

    assert aucs.shape == (2,)
    assert cov.shape == (2, 2)
    # Ayni ornekler -> kovaryans genelde sifirdan buyuk olmali
    assert cov[0, 1] != 0.0
    # Kovaryans matrisi simetrik
    assert cov[0, 1] == pytest.approx(cov[1, 0])


def test_delong_diff_variance_includes_covariance():
    rng = np.random.RandomState(1)
    y = np.r_[np.ones(80), np.zeros(220)]
    p1 = np.clip(rng.rand(300) + y * 0.4, 0, 1)
    p2 = p1 + rng.rand(300) * 0.02  # neredeyse ayni -> yuksek korelasyon

    d = delong_test(y, p1, p2)
    var_sum = d["var_model"] + d["var_baseline"]
    implied_var_diff = (d["auc_difference"] / d["z_statistic"]) ** 2 if d["z_statistic"] else 0.0

    assert d["method"] == "paired_delong"
    assert d["covariance"] > 0
    # Kovaryans dahil edilince fark varyansi iki varyansin toplamindan kucuk olur
    assert implied_var_diff < var_sum
    assert d["diff_95ci"][0] < d["auc_difference"] < d["diff_95ci"][1]


def test_holm_bonferroni_monotone_and_bounded():
    p = [0.01, 0.04, 0.03, 0.20]
    adj = holm_bonferroni(p)
    assert np.all(adj >= np.array(p) - 1e-12)
    assert np.all(adj <= 1.0)
    order = np.argsort(p)
    assert np.all(np.diff(adj[order]) >= -1e-12)


# ---------------------------------------------------------------------------
# 2.3 ECE bin alignment
# ---------------------------------------------------------------------------

def test_calibration_bins_preserve_empty_bins():
    y = np.array([0, 1, 1, 0, 1, 0])
    p = np.array([0.55, 0.62, 0.71, 0.66, 0.58, 0.69])  # ilk 5 bin bos
    bins = compute_calibration_bins(y, p, n_bins=10)

    assert len(bins) == 10
    assert all(b["n"] == 0 for b in bins[:5])
    ece = expected_calibration_error(bins)
    # Elle yeniden hesapla: ayni bin kaynagi -> esit
    manual = 0.0
    for b in bins:
        if b["n"] > 0:
            manual += (b["n"] / len(y)) * abs(b["pred_mean"] - b["true_mean"])
    assert ece == pytest.approx(manual)


def test_calibration_last_bin_includes_one():
    bins = compute_calibration_bins(np.array([1.0]), np.array([1.0]), n_bins=10)
    nonempty = [b for b in bins if b["n"] > 0]
    assert len(nonempty) == 1
    assert nonempty[0]["bin"] == 9


# ---------------------------------------------------------------------------
# 2.4 / 2.5 / 2.6 pipeline
# ---------------------------------------------------------------------------

def _quality_ok(meta, row):
    return 0.0, "YUKSEK", []


def _tect_unknown(lat, lon):
    return "UNKNOWN"


def _tect_penalty(cls, lt):
    return 0.0, "x"


BASE_FEATS = {"count_0_1y": 5, "count_1_2y": 5, "count_2_3y": 5, "w3_n_events": 15}


def test_model_unavailable_is_invalid_not_low_risk():
    r = evaluate_short_term(
        BASE_FEATS, {},
        predict_standard=lambda r: None,
        predict_debiased=lambda r: None,
        compute_quality_penalty=_quality_ok,
        classify_tectonics=_tect_unknown,
        compute_tectonic_penalty=_tect_penalty,
        calibrator=None, lat=1, lon=1,
    )
    assert r["valid"] is False
    assert r["status"] == "MODEL_UNAVAILABLE"
    assert r["st_adjusted"] is None
    assert r["confidence"] is None


def test_standard_fallback_without_calibration_caps_confidence():
    r = evaluate_short_term(
        BASE_FEATS, {},
        predict_standard=lambda r: 0.8,
        predict_debiased=lambda r: None,
        compute_quality_penalty=_quality_ok,
        classify_tectonics=_tect_unknown,
        compute_tectonic_penalty=_tect_penalty,
        calibrator=None, lat=1, lon=1,
    )
    assert r["valid"] is True
    assert r["model_source"] == "standard_fallback"
    assert r["calibration_applied"] is False
    assert r["confidence"] != "YUKSEK"


def test_calibration_applied_before_penalty():
    r = evaluate_short_term(
        BASE_FEATS, {},
        predict_standard=lambda r: 0.8,
        predict_debiased=lambda r: 0.8,
        compute_quality_penalty=_quality_ok,
        classify_tectonics=_tect_unknown,
        compute_tectonic_penalty=lambda cls, lt: (0.1, "ceza"),
        calibrator=lambda p: p * 0.5,
        lat=1, lon=1,
    )
    assert r["calibration_applied"] is True
    # kalibre = 0.4, ceza = 0.1 -> 0.3
    assert r["st_adjusted"] == pytest.approx(0.3, abs=1e-4)
    assert r["st_base_calibrated"] == pytest.approx(0.4, abs=1e-4)


def test_is_missing_catches_nan():
    assert is_missing(float("nan")) is True
    assert is_missing(None) is True
    assert is_missing(0) is False
    assert is_missing(5.0) is False


def test_quality_penalty_treats_nan_as_missing():
    feats = {
        "w1_b_value": float("nan"),
        "z_rate_1y": float("nan"), "z_b_value_1y": float("nan"),
        "z_max_mw_1y": float("nan"), "z_dist_1y": float("nan"),
    }
    meta = {"b_quality": "LOW", "n_total": 10, "n_above_mc": 5, "b1_n": 3}
    pen, level, reasons = qar.compute_quality_penalty(meta, feats)
    assert pen > 0.0
    assert any("w1_b_value" in r for r in reasons)
    assert any("Z-score" in r for r in reasons)


# ---------------------------------------------------------------------------
# 2.6 hazard gating
# ---------------------------------------------------------------------------

def test_hazard_not_produced_without_short_term():
    zone = {"recurrence_years": 250, "lat": 40, "lon": 29}
    lt = {"score": 0.5, "level": "ORTA", "factors": []}
    for st in ({"valid": False, "st_adjusted": None}, {}):
        h = compute_hazard_scores(zone, lt, st)
        assert h.get("valid") is False
        assert "30d" not in h


def test_hazard_labelled_model_implied():
    zone = {"recurrence_years": 250, "lat": 40, "lon": 29}
    lt = {"score": 0.5, "level": "ORTA", "factors": []}
    h = compute_hazard_scores(
        zone, lt, {"valid": True, "st_adjusted": 0.5, "confidence": "ORTA"})
    assert h["valid"] is True
    assert h["claim_scope"] == "model_implied_operational_hazard"


# ---------------------------------------------------------------------------
# 3.1 tectonic UNKNOWN
# ---------------------------------------------------------------------------

def test_unclassified_location_is_unknown_not_active_boundary():
    # Uzak okyanus: tanimli merkezlerin hicbirine yakin degil
    assert qar.classify_tectonics(-60.0, -160.0) == "UNKNOWN"


def test_known_region_still_classified():
    assert qar.classify_tectonics(40.77, 29.00) == "STRIKE_SLIP"


def test_unknown_tectonic_carries_penalty():
    pen, reason = qar.compute_tectonic_penalty("UNKNOWN")
    assert pen > 0.0
