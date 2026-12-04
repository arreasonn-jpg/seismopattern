#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
SeismoPattern - Quality-Adjusted Short-Term Risk
=================================================
Debiased model + veri kalitesi cezasi + tektonik prior.

Adimlar (kanonik pipeline - risk_pipeline.evaluate_short_term):
1. Feature extraction
2. Debiased model inference (magnitude-free)
3. Kalibrasyon (ceza ONCESI)
4. Veri kalitesi cezasi + tektonik prior
5. Operasyonel risk donusumu

Model yuklenemezse ANALIZ GECERSIZ done (skor uretilmez).

Kullanim:
  python scripts/quality_adjusted_risk.py --lat 40.77 --lon 29.00
  python scripts/quality_adjusted_risk.py --test-all
"""

import json
import math
import argparse
import numpy as np
import pandas as pd
import joblib
import warnings
warnings.filterwarnings("ignore")

from pathlib import Path
from datetime import datetime

import sys
sys.path.insert(0, str(Path(__file__).parent))

try:
    from isc_fetch_v2 import fetch_and_analyze
    HAS_ISC = True
except Exception:
    HAS_ISC = False

try:
    from risk_pipeline import (
        evaluate_short_term, is_missing, add_derived_features,
        PIPELINE_VERSION, risk_level,
    )
    HAS_PIPELINE = True
except Exception:
    HAS_PIPELINE = False

    def is_missing(value):
        if value is None:
            return True
        try:
            return bool(pd.isna(value))
        except (TypeError, ValueError):
            return False

    def add_derived_features(features):
        return dict(features)

    PIPELINE_VERSION = "legacy"

    def risk_level(s):
        if s is None:
            return None
        if s >= 0.75: return "KRITIK"
        if s >= 0.60: return "YUKSEK"
        if s >= 0.45: return "ORTA"
        if s >= 0.30: return "DIKKAT"
        return "DUSUK"

OUTPUT_DIR = Path("output/quality_risk")
OUTPUT_DIR.mkdir(exist_ok=True)

DEB_MODEL_PATH = Path("output/counterfactual/debiased_model.joblib")
DEB_FEAT_PATH = Path("output/counterfactual/debiased_features.json")
MODEL_DIR = Path("output/models")
CALIBRATED_DIR = Path("output/calibrated_models")
CAL_FEAT_PATH = CALIBRATED_DIR / "calibrated_features.json"
CAL_ISO_PATH = CALIBRATED_DIR / "calibration_isotonic.json"


def load_debiased():
    if DEB_MODEL_PATH.exists() and DEB_FEAT_PATH.exists():
        model = joblib.load(DEB_MODEL_PATH)
        with open(DEB_FEAT_PATH) as f:
            feats = json.load(f)
        return model, feats
    return None, None


def load_standard():
    models = {}
    fl_path = MODEL_DIR / "feature_lists.json"
    if fl_path.exists():
        with open(fl_path) as f:
            fl = json.load(f)
        for pt in ["TIP_A", "TIP_B", "TIP_C"]:
            p = MODEL_DIR / f"model_{pt}.joblib"
            if p.exists():
                models[pt] = (joblib.load(p), fl.get(pt, []))
    return models


def load_calibrator():
    """Isotonic kalibratorunu yukle (ham skor -> kalibre olasilik)."""
    if not CAL_ISO_PATH.exists():
        return None
    try:
        with open(CAL_ISO_PATH) as f:
            data = json.load(f)
        xs = [float(x) for x in data["x"]]
        ys = [float(y) for y in data["y"]]
        if len(xs) < 2 or len(xs) != len(ys):
            return None

        def _interp(p):
            return float(np.interp(float(p), xs, ys))

        return _interp
    except Exception:
        return None


DEB_MODEL, DEB_FEATS = load_debiased()
STD_MODELS = load_standard()
CALIBRATOR = load_calibrator() if HAS_PIPELINE else None


# =========================================================
# TEKTONIK SINIFLANDIRMA
# =========================================================

def classify_tectonics(lat, lon):
    """Koordinattan tektonik rejimi tahmin et."""
    stable_zones = [
        (60.0, 10.0, 800, "STABLE_CRATON"),    # Baltica
        (-25.0, 135.0, 1200, "STABLE_CRATON"), # Avustralya
        (55.0, -95.0, 1000, "STABLE_CRATON"),  # Kanada
        (-15.0, -47.0, 900, "STABLE_CRATON"),  # Brezilya
        (62.0, 26.0, 600, "STABLE_CRATON"),    # Fennoskandia
        (25.0, 5.0, 800, "STABLE_CRATON"),     # Sahara
        (60.0, 100.0, 900, "STABLE_CRATON"),   # Sibirya
        (-29.0, 24.0, 800, "STABLE_CRATON"),   # Guney Afrika
        (-20.0, 25.0, 700, "STABLE_CRATON"),   # Kalahari
        (45.0, 25.0, 500, "STABLE_CRATON"),    # Dogu Avrupa
    ]
    subduction_zones = [
        (38.30, 142.37, 500, "SUBDUCTION"),    # Japonya
        (-35.0, -72.0, 800, "SUBDUCTION"),     # Sili
        (-12.0, -77.0, 600, "SUBDUCTION"),     # Peru
        (45.5, -125.0, 700, "SUBDUCTION"),     # Cascadia
        (1.0, 95.0, 600, "SUBDUCTION"),        # Sumatra
        (16.0, 119.5, 600, "SUBDUCTION"),      # Manila
        (33.0, 135.0, 400, "SUBDUCTION"),      # Nankai
        (28.0, 84.0, 500, "SUBDUCTION"),       # Himalaya
    ]
    ss_zones = [
        (40.0, 29.0, 600, "STRIKE_SLIP"),      # KAF / Marmara
        (37.0, 37.0, 400, "STRIKE_SLIP"),      # DAF
        (34.0, -118.0, 500, "STRIKE_SLIP"),    # San Andreas
        (35.5, 35.5, 400, "STRIKE_SLIP"),      # Olu Deniz
    ]
    normal_zones = [
        (-2.0, 36.0, 800, "NORMAL_RIFT"),      # Dogu Afrika
        (35.0, 135.0, 400, "NORMAL_RIFT"),     # Japonya ic
    ]

    def hav_km(la1, lo1, la2, lo2):
        la1, lo1, la2, lo2 = map(math.radians, [la1, lo1, la2, lo2])
        dlat, dlon = la2 - la1, lo2 - lo1
        a = math.sin(dlat/2)**2 + math.cos(la1)*math.cos(la2)*math.sin(dlon/2)**2
        return 6371 * 2 * math.asin(math.sqrt(a))

    candidates = []
    for zones in [stable_zones, subduction_zones, ss_zones, normal_zones]:
        for z_lat, z_lon, z_radius, z_class in zones:
            d = hav_km(lat, lon, z_lat, z_lon)
            if d < z_radius:
                candidates.append((d, z_class))

    if not candidates:
        # Tanimli merkeze yakin olmayan nokta OTOMATIK aktif sinir SAYILMAZ.
        geom = _classify_from_fault_geometry(lat, lon)
        return geom if geom else "UNKNOWN"

    candidates.sort(key=lambda x: x[0])
    return candidates[0][1]


_FAULT_GEOM_CACHE = {"data": None}


def _load_fault_geometry():
    """GEM aktif fay veri setini tembel yukle (yoksa None)."""
    if _FAULT_GEOM_CACHE["data"] is not None:
        return _FAULT_GEOM_CACHE["data"]
    path = Path(__file__).parent.parent / "data" / "faults" / "gem_active_faults.geojson"
    if not path.exists():
        _FAULT_GEOM_CACHE["data"] = False
        return False
    try:
        with open(path, "r", encoding="utf-8") as f:
            gj = json.load(f)
        feats = gj.get("features", [])
        _FAULT_GEOM_CACHE["data"] = feats
        return feats
    except Exception:
        _FAULT_GEOM_CACHE["data"] = False
        return False


def _classify_from_fault_geometry(lat, lon):
    """Gerçek fay geometrisine göre aktif sinir mi? (yoksa None)"""
    feats = _load_fault_geometry()
    if not feats:
        return None
    try:
        from shapely.geometry import shape, Point
    except Exception:
        return None
    try:
        pt = Point(lon, lat)
        for feat in feats:
            geom = feat.get("geometry")
            if not geom:
                continue
            shp = shape(geom)
            if shp.contains(pt) or shp.distance(pt) <= 0.5:
                return "ACTIVE_BOUNDARY_GENERAL"
    except Exception:
        return None
    return None


# =========================================================
# VERİ KALİTESİ CEZASI
# =========================================================

def compute_quality_penalty(meta, features):
    """
    Veri kalitesine gore ceza hesapla.
    NaN/None eksik veri olarak ele alinir (is_missing). Sifir, eksik degildir.
    """
    penalty = 0.0
    reasons = []

    b_quality = meta.get("b_quality", "LOW")
    n_total = meta.get("n_total", 0) or 0
    n_above_mc = meta.get("n_above_mc", 0) or 0
    b1_n = meta.get("b1_n", 0) or 0

    if b_quality == "LOW":
        penalty += 0.15
        reasons.append("b-degeri kalitesi DUSUK (+0.15 ceza)")
    elif b_quality == "MEDIUM":
        penalty += 0.07
        reasons.append("b-degeri kalitesi ORTA (+0.07 ceza)")

    if n_total < 20:
        penalty += 0.12
        reasons.append(f"Cok az olay ({n_total}, +0.12 ceza)")
    elif n_total < 50:
        penalty += 0.08
        reasons.append(f"Az olay ({n_total}, +0.08 ceza)")
    elif n_total < 100:
        penalty += 0.04
        reasons.append(f"Orta olay ({n_total}, +0.04 ceza)")

    if n_above_mc < 15:
        penalty += 0.10
        reasons.append(f"Mc ustu az olay ({n_above_mc}, +0.10 ceza)")
    elif n_above_mc < 30:
        penalty += 0.05
        reasons.append(f"Mc ustu orta olay ({n_above_mc}, +0.05 ceza)")

    if b1_n < 10:
        penalty += 0.06
        reasons.append(f"Son 1y b hesabi zayif (n={b1_n}, +0.06 ceza)")

    # w1_b_value eksik (None VE NaN yakalanir)
    if is_missing(features.get("w1_b_value")):
        penalty += 0.05
        reasons.append("w1_b_value hesaplanamadi/eksik (+0.05 ceza)")

    # z-score'lar eksikse (NaN dahil). Eksik != 0.
    z_keys = ["z_rate_1y", "z_b_value_1y", "z_max_mw_1y", "z_dist_1y"]
    z_values = [features.get(k) for k in z_keys]
    z_all_missing = all(is_missing(v) for v in z_values)
    z_any_missing = any(is_missing(v) for v in z_values)
    if z_all_missing:
        penalty += 0.04
        reasons.append("Z-score tamamen eksik (+0.04 ceza)")
    elif z_any_missing:
        penalty += 0.02
        reasons.append("Z-score kismen eksik (+0.02 ceza)")

    penalty = min(0.40, round(penalty, 4))

    if penalty <= 0.05:
        quality_level = "YUKSEK"
    elif penalty <= 0.15:
        quality_level = "ORTA"
    elif penalty <= 0.25:
        quality_level = "DUSUK"
    else:
        quality_level = "COK_DUSUK"

    return penalty, quality_level, reasons


# =========================================================
# TEKTONİK PRIOR CEZASI
# =========================================================

def compute_tectonic_penalty(tectonic_class, lt_score=None):
    if tectonic_class == "STABLE_CRATON":
        penalty = 0.18
        reason = "Stabil kraton bolgesi (+0.18 ceza)"
    elif tectonic_class == "ACTIVE_BOUNDARY_GENERAL":
        penalty = 0.02
        reason = "Genel aktif sinir (+0.02 ceza)"
    elif tectonic_class == "NORMAL_RIFT":
        penalty = 0.05
        reason = "Normal fay/rift bolgesi (+0.05 ceza)"
    elif tectonic_class == "SUBDUCTION":
        penalty = 0.00
        reason = "Subduction zonu (ceza yok)"
    elif tectonic_class == "STRIKE_SLIP":
        penalty = 0.00
        reason = "Dogrultu atimli fay (ceza yok)"
    elif tectonic_class == "UNKNOWN":
        penalty = 0.08
        reason = "Tektonik rejim bilinmiyor (+0.08 ceza, belirsizlik)"
    else:
        penalty = 0.03
        reason = f"Bilinmeyen tektonik ({tectonic_class}, +0.03 ceza)"

    return round(penalty, 4), reason


# =========================================================
# STANDARD MODEL SHORT-TERM SKORU
# =========================================================

def predict_standard_short_term(features):
    """Tip bazli standart model. Model yoksa None."""
    if not STD_MODELS:
        return None

    row = add_derived_features(features)

    qr = row.get("quiescence_ratio")
    acc = row.get("accel_90d")
    n3 = row.get("w3_n_events", 0)
    if is_missing(n3):
        n3 = 0

    if is_missing(qr) or n3 < 3:
        pt = "TIP_C"
    elif qr < 0.5:
        pt = "TIP_B"
    elif qr >= 1.0:
        pt = "TIP_A"
    elif 0.5 <= qr < 0.8:
        pt = "TIP_A" if (not is_missing(acc) and acc >= 1.5) else "TIP_B"
    else:
        pt = "TIP_A"

    comp = {}
    for tip, (pipe, feats) in STD_MODELS.items():
        try:
            x = pd.DataFrame([{f: row.get(f, np.nan) for f in feats}])
            comp[tip] = float(pipe.predict_proba(x)[0, 1])
        except Exception:
            pass

    valid = {k: v for k, v in comp.items() if v is not None}
    if not valid:
        return None

    weights = {"TIP_A": 1.0, "TIP_B": 1.2, "TIP_C": 0.5}
    primary = valid.get(pt)
    ws = sum(weights.get(t, 1.0) * s for t, s in valid.items())
    wt = sum(weights.get(t, 1.0) for t in valid)
    ens = ws / wt if wt > 0 else 0.5

    return round(0.7 * primary + 0.3 * ens if primary else ens, 4)


# =========================================================
# DEBIASED MODEL SKORU
# =========================================================

def predict_debiased(features):
    """Magnitude-free debiased model. Model yoksa None."""
    if DEB_MODEL is None or DEB_FEATS is None:
        return None

    row = add_derived_features(features)
    try:
        x = pd.DataFrame([{f: row.get(f, np.nan) for f in DEB_FEATS}])
        return round(float(DEB_MODEL.predict_proba(x)[0, 1]), 4)
    except Exception:
        return None


# =========================================================
# KANONIK SONUC
# =========================================================

def _build_quality_adjusted_result(lat, lon, feats, meta, lt_score=None, ref_date=None):
    """Hazir feature + meta uzerinden kanonik pipeline ile skor hesapla."""
    meta = meta or {}

    result = evaluate_short_term(
        feats=feats,
        meta=meta,
        predict_standard=predict_standard_short_term,
        predict_debiased=predict_debiased,
        compute_quality_penalty=compute_quality_penalty,
        classify_tectonics=classify_tectonics,
        compute_tectonic_penalty=compute_tectonic_penalty,
        calibrator=CALIBRATOR,
        lat=lat,
        lon=lon,
        lt_score=lt_score,
    )

    result["ref_date"] = ref_date
    result.setdefault("meta", {
        "n_total": meta.get("n_total"),
        "n_above_mc": meta.get("n_above_mc"),
        "mc": meta.get("mc"),
        "b_quality": meta.get("b_quality"),
        "b1_n": meta.get("b1_n"),
        "source": meta.get("source"),
    })
    return result


def compute_quality_adjusted_from_data(lat, lon, feats, meta, lt_score=None, ref_date=None):
    """app / dual_risk icin hazir feature seti uzerinden skor."""
    return _build_quality_adjusted_result(
        lat=lat, lon=lon, feats=feats, meta=meta,
        lt_score=lt_score, ref_date=ref_date,
    )


# =========================================================
# ANA FONKSİYON
# =========================================================

def compute_quality_adjusted_risk(lat, lon, ref_date=None,
                                   lt_score=None, min_mag=2.5,
                                   radius_km=300):
    """Tam kalite-ayarli kisa vadeli risk hesapla."""
    if HAS_ISC:
        feats, meta, err = fetch_and_analyze(
            lat, lon, radius_km, min_mag,
            ref_date=ref_date, use_cache=True
        )
    else:
        feats, meta, err = None, None, "ISC yok"

    if feats is None:
        return {
            "valid": False,
            "status": "DATA_UNAVAILABLE",
            "error": err,
            "st_raw": None,
            "st_debiased": None,
            "st_adjusted": None,
            "st_adjusted_level": None,
            "confidence": None,
            "pipeline_version": PIPELINE_VERSION,
            "claim_scope": "none",
        }

    return _build_quality_adjusted_result(
        lat=lat, lon=lon, feats=feats, meta=meta,
        lt_score=lt_score, ref_date=ref_date,
    )


# =========================================================
# TOPLU TEST
# =========================================================

def test_all():
    print("=" * 72)
    print("QUALITY-ADJUSTED RISK - TOPLU TEST")
    print("=" * 72)

    locations = [
        ("Marmara",         40.77,  29.00, None,         None),
        ("Cascadia",        45.50, -125.0, None,         None),
        ("Manila",          16.00, 119.50, None,         None),
        ("Norveç (stabil)", 60.00,  10.00, None,         None),
        ("Avustralya ic",  -25.00, 135.00, None,         None),
        ("Kanada kalkan",   55.00, -95.00, None,         None),
        ("Sibirya",         60.00, 100.00, None,         None),
        ("Izmit oncesi",    40.75,  29.86, "1999-07-17", None),
        ("Tohoku oncesi",   38.30, 142.37, "2011-02-11", None),
        ("K.Maras oncesi",  37.22,  37.02, "2023-01-06", None),
    ]

    results = []
    print(f"\n{'Bolge':<22} {'RAW':>7} {'DEB':>7} {'ADJ':>7} "
          f"{'Q_PEN':>7} {'T_PEN':>7} {'CONF':<8} {'TECT'}")
    print("-" * 92)

    for name, lat, lon, ref, lt in locations:
        try:
            r = compute_quality_adjusted_risk(lat, lon, ref, lt)
            if r.get("error"):
                print(f"  {name:<20} ANALIZ GECERSIZ: {r['error']}")
                continue

            raw = r.get("st_raw")
            deb = r.get("st_debiased")
            adj = r.get("st_adjusted")
            qp = r.get("quality_penalty", 0)
            tp = r.get("tectonic_penalty", 0)
            conf = r.get("confidence") or "N/A"
            tect = (r.get("tectonic_class") or "?")[:20]

            if adj is None:
                print(f"  {name:<20} ANALIZ GECERSIZ: model/veri yok ({r.get('status')})")
                continue

            print(f"  {name:<20} {(raw if raw is not None else 0)*100:>6.1f}% "
                  f"{(deb if deb is not None else 0)*100:>6.1f}% {adj*100:>6.1f}% "
                  f"{qp:>7.3f} {tp:>7.3f} {conf:<8} {tect}")
            results.append({"name": name, **r})
        except Exception as e:
            print(f"  {name}: HATA {e}")

    report_path = OUTPUT_DIR / "quality_adjusted_report.json"
    with open(report_path, "w", encoding="utf-8") as f:
        json.dump(results, f, indent=2, default=str)
    print(f"\nRapor: {report_path}")
    return results


def get_adjusted_risk_for_app(lat, lon, ref_date=None, lt_score=None):
    """app.py'den cagirilacak ana fonksiyon."""
    return compute_quality_adjusted_risk(lat, lon, ref_date, lt_score)


# =========================================================
# MAIN
# =========================================================

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--lat", type=float, default=None)
    ap.add_argument("--lon", type=float, default=None)
    ap.add_argument("--refdate", type=str, default=None)
    ap.add_argument("--lt-score", type=float, default=None)
    ap.add_argument("--test-all", action="store_true")
    args = ap.parse_args()

    if args.test_all:
        test_all()
    elif args.lat is not None and args.lon is not None:
        r = compute_quality_adjusted_risk(args.lat, args.lon, args.refdate, args.lt_score)
        if r.get("error") or r.get("st_adjusted") is None:
            print(f"ANALIZ GECERSIZ: {r.get('error') or r.get('status')}")
        else:
            print(f"\nKonum: {args.lat}, {args.lon}")
            print(f"Tektonik: {r['tectonic_class']}")
            print(f"Veri kalitesi: {r['data_quality']}")
            print(f"Kalibrasyon uygulandi: {r.get('calibration_applied')}")
            print(f"Pipeline surumu: {r.get('pipeline_version')}")
            print(f"\nSkorlar:")
            print(f"  ST Raw      : {(r['st_raw'] if r['st_raw'] is not None else 0)*100:.1f}%")
            print(f"  ST Debiased : {(r['st_debiased'] if r['st_debiased'] is not None else 0)*100:.1f}%")
            print(f"  Kalite ceza : -{r['quality_penalty']*100:.1f}%")
            print(f"  Tektonik ceza: -{r['tectonic_penalty']*100:.1f}%")
            print(f"  ST Adjusted : {r['st_adjusted']*100:.1f}% [{r['st_adjusted_level']}]")
            print(f"  Guven       : {r['confidence']}")
            print(f"\nGerekce:")
            for reason in r["reasons"]:
                print(f"  - {reason}")
    else:
        print("Kullanim:")
        print("  python scripts/quality_adjusted_risk.py --test-all")
        print("  python scripts/quality_adjusted_risk.py --lat 40.77 --lon 29.00")


if __name__ == "__main__":
    main()
