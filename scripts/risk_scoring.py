"""Shared feature derivation and operational risk scoring."""

import numpy as np
import pandas as pd


RISK_THRESHOLDS = (
    (0.75, "KRITIK", "K"),
    (0.60, "YUKSEK", "Y"),
    (0.45, "ORTA", "O"),
    (0.30, "DIKKAT", "D"),
)


def risk_level(score):
    """Return the operational label; this is not an event probability."""
    for threshold, label, _ in RISK_THRESHOLDS:
        if score >= threshold:
            return label
    return "DUSUK"


def risk_class(score):
    for threshold, _, label in RISK_THRESHOLDS:
        if score >= threshold:
            return label
    return "L"


def rule_based_type(row):
    qr = row.get("quiescence_ratio")
    acc = row.get("accel_90d")
    n3 = row.get("w3_n_events", 0) or 0

    if qr is None or pd.isna(qr) or n3 < 3:
        return "TIP_C"
    if qr < 0.5:
        return "TIP_B"
    if qr >= 1.0:
        return "TIP_A"
    if 0.5 <= qr < 0.8:
        if acc is not None and not pd.isna(acc) and acc >= 1.5:
            return "TIP_A"
        return "TIP_B"
    return "TIP_A"


def add_derived(features):
    """Derive model features without converting missing measurements to zero."""
    row = features.copy()
    c0 = float(row.get("count_0_1y", 0) or 0)
    c1 = float(row.get("count_1_2y", 0) or 0)
    c2 = float(row.get("count_2_3y", 0) or 0)

    row["count_linear_trend"] = c0 - c2
    row["count_accel_ratio"] = c0 / ((c1 + c2) / 2.0 + 1e-6)

    def safe_diff(a, b):
        try:
            if a is None or b is None:
                return np.nan
            return float(a) - float(b)
        except (TypeError, ValueError):
            return np.nan

    row["b_drop_w3_w1"] = safe_diff(row.get("w3_b_value"), row.get("w1_b_value"))
    row["spatial_focus_change"] = safe_diff(
        row.get("w3_mean_dist_km"), row.get("w1_mean_dist_km")
    )
    row["depth_change_km"] = safe_diff(
        row.get("w1_mean_depth_km"), row.get("w3_mean_depth_km")
    )

    if not row.get("quiescence_ratio"):
        previous = (c1 + c2) / 2.0
        row["quiescence_ratio"] = c0 / previous if previous > 0 else np.nan
    if not row.get("w3_n_events"):
        row["w3_n_events"] = c0 + c1 + c2
    if not row.get("w1_n_events"):
        row["w1_n_events"] = c0
    return row


def predict_risk(features, models, feature_lists=None):
    """Produce the operational score used by both API and PDF reports."""
    row = add_derived(features)
    pattern_type = rule_based_type(row)
    component_scores = {}

    for tip, (pipeline, feature_names) in models.items():
        if pipeline is None:
            continue
        try:
            values = pd.DataFrame([{name: row.get(name, np.nan) for name in feature_names}])
            probability = float(pipeline.predict_proba(values)[0, 1])
            component_scores[tip] = round(probability, 4)
        except Exception:
            component_scores[tip] = None

    valid = {key: value for key, value in component_scores.items() if value is not None}
    if not valid:
        return {"error": "Model skoru hesaplanamadi"}

    weights = {"TIP_A": 1.0, "TIP_B": 1.2, "TIP_C": 0.5}
    primary = component_scores.get(pattern_type)
    weighted_sum = sum(weights.get(tip, 1.0) * score for tip, score in valid.items())
    total_weight = sum(weights.get(tip, 1.0) for tip in valid)
    ensemble = weighted_sum / total_weight if total_weight > 0 else 0.5
    final = 0.7 * primary + 0.3 * ensemble if primary is not None else ensemble
    final = round(float(final), 4)

    if "CALIBRATED" in models:
        calibrated_pipeline, calibrated_features = models["CALIBRATED"]
        try:
            values = pd.DataFrame([
                {name: row.get(name, np.nan) for name in calibrated_features}
            ])
            calibrated_score = float(calibrated_pipeline.predict_proba(values)[0, 1])
            final = round(0.70 * final + 0.30 * calibrated_score, 4)
            component_scores["CALIBRATED"] = round(calibrated_score, 4)
        except Exception as exc:
            component_scores["CALIBRATED"] = f"HATA: {exc}"

    confidence_issues = []
    n_total = row.get("w3_n_events", 0) or 0
    if n_total < 20:
        confidence_issues.append("Az veri")
    if row.get("w1_b_value") is None:
        confidence_issues.append("Son 1 yil b-degeri yok")
    if all(
        row.get(key, 0) == 0 or row.get(key, 0) is None
        for key in ["z_rate_1y", "z_b_value_1y", "z_max_mw_1y", "z_dist_1y"]
    ):
        confidence_issues.append("Normalize z-score eksik")

    if n_total < 50 and row.get("w1_b_value") is None:
        confidence = "DUSUK"
    elif len(confidence_issues) >= 2:
        confidence = "DUSUK"
    elif len(confidence_issues) == 1:
        confidence = "ORTA"
    else:
        confidence = "YUKSEK"

    parts = []
    if pattern_type == "TIP_A":
        parts.append("Aktivasyon sablonu tespit edildi")
    elif pattern_type == "TIP_B":
        parts.append("Sismik sessizlik sablonu tespit edildi")
    else:
        parts.append("Belirsiz sablon")

    qr = row.get("quiescence_ratio")
    if qr is not None and not pd.isna(qr):
        if qr < 0.5:
            parts.append(f"Aktivite onceki doneme gore %{(1 - qr) * 100:.0f} azaldi")
        elif qr > 1.5:
            parts.append(f"Aktivite onceki doneme gore %{(qr - 1) * 100:.0f} artti")

    b1 = row.get("w1_b_value")
    b3 = row.get("w3_b_value")
    if b1 is not None and b3 is not None and not pd.isna(b1) and not pd.isna(b3):
        b1f, b3f = float(b1), float(b3)
        direction = "dustu" if b3f > b1f else "artti"
        parts.append(f"b-degeri {direction} ({b3f:.2f}->{b1f:.2f})")

    return {
        "pattern_type": pattern_type,
        "risk_score": final,
        "risk_level": risk_level(final),
        "risk_class": risk_class(final),
        "component_scores": component_scores,
        "interpretation": " | ".join(parts),
        "confidence": confidence,
        "confidence_issues": confidence_issues,
        "quiescence_ratio": round(float(qr), 3) if qr is not None and not pd.isna(qr) else None,
        "score_semantics": "operational_risk_score_not_event_probability",
    }
