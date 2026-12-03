import numpy as np
import pytest

from risk_scoring import add_derived, predict_risk, risk_level


class ConstantModel:
    def __init__(self, probability):
        self.probability = probability

    def predict_proba(self, values):
        assert "b_drop_w3_w1" in values
        return np.array([[1.0 - self.probability, self.probability]])


@pytest.mark.parametrize(
    ("score", "expected"),
    [(0.75, "KRITIK"), (0.60, "YUKSEK"), (0.45, "ORTA"), (0.30, "DIKKAT"), (0.29, "DUSUK")],
)
def test_risk_level_boundaries(score, expected):
    assert risk_level(score) == expected


def test_derived_features_preserve_missing_measurements():
    row = add_derived({"count_0_1y": 4, "count_1_2y": 2, "count_2_3y": 2})
    assert np.isnan(row["b_drop_w3_w1"])
    assert np.isnan(row["spatial_focus_change"])
    assert np.isnan(row["depth_change_km"])


def test_pdf_summary_uses_live_score_and_calibration():
    features = {
        "count_0_1y": 4,
        "count_1_2y": 2,
        "count_2_3y": 2,
        "w3_n_events": 8,
        "quiescence_ratio": 1.0,
    }
    models = {
        "TIP_A": (ConstantModel(0.8), ["b_drop_w3_w1"]),
        "CALIBRATED": (ConstantModel(0.5), ["b_drop_w3_w1"]),
    }
    live = predict_risk(features, models)

    import app

    original_models = app.MODELS
    try:
        app.MODELS = models
        pdf = app._compute_pdf_risk_summary(features)
    finally:
        app.MODELS = original_models

    assert live["risk_score"] == pytest.approx(0.6785)
    assert pdf["score"] == live["risk_score"]
    assert pdf["level"] == live["risk_level"]
    assert pdf["components"] == live["component_scores"]


def test_debiased_endpoint_handles_critical_score(monkeypatch):
    import app

    class HighScoreModel:
        def predict_proba(self, values):
            return np.array([[0.1, 0.9]])

    monkeypatch.setattr(app, "_DEBIASED_MODEL", HighScoreModel())
    monkeypatch.setattr(app, "_DEBIASED_FEATS", ["b_drop_w3_w1"])
    monkeypatch.setattr(app, "fetch_best", lambda *args: ({}, {"source": "test"}))

    response = app.app.test_client().get("/api/debiased_predict?lat=40&lon=29")
    assert response.status_code == 200
    assert response.get_json()["debiased_level"] == "KRITIK"
