#!/usr/bin/env python3
# -*- coding: utf-8 -*-

import json
import math
import os
import sys
import warnings
from datetime import datetime, timedelta, timezone
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
import requests
from flask import Flask, jsonify, render_template_string, request

# Model registry for contextualized metrics
sys.path.insert(0, "scripts")
try:
    from model_registry import get_registry
    HAS_REGISTRY = True
except Exception:
    HAS_REGISTRY = False

# =========================================================
# PERFORMANS: GLOBAL LAZY-LOAD CACHE
# =========================================================

import time as _time
import threading
_STARTUP = _time.time()

# Tüm modüller burada bir kez yüklenir
# Sonraki çağrılarda cache'ten döner

# Model cache (zaten var, dokunmuyoruz)
# MODELS, FL = load_models() — bu zaten dosyanın altında

# Debiased model cache
_DEB_MODEL_CACHE = None
_DEB_FEATS_CACHE = None

def _get_debiased():
    global _DEB_MODEL_CACHE, _DEB_FEATS_CACHE
    if _DEB_MODEL_CACHE is None:
        deb_path = Path("output/counterfactual/debiased_model.joblib")
        deb_feat_path = Path("output/counterfactual/debiased_features.json")
        if deb_path.exists() and deb_feat_path.exists():
            _DEB_MODEL_CACHE = joblib.load(deb_path)
            with open(deb_feat_path) as f:
                _DEB_FEATS_CACHE = json.load(f)
    return _DEB_MODEL_CACHE, _DEB_FEATS_CACHE


# Query cache (ISC+USGS sonuçları)
_QUERY_CACHE_TTL = 7200  # 2 saat

warnings.filterwarnings("ignore")

app = Flask(__name__)

# CORS: production'da izin verilen origin'leri CORS_ALLOWED_ORIGINS env'i ile
# sinirla (virgulle ayrilmis). Bos ise herkese acik kalir (genel API).
_CORS_ALLOWED = {
    o.strip() for o in os.environ.get("CORS_ALLOWED_ORIGINS", "").split(",")
    if o.strip()
}


@app.after_request
def add_cors_headers(response):
    origin = request.headers.get("Origin")
    if _CORS_ALLOWED:
        if origin in _CORS_ALLOWED:
            response.headers["Access-Control-Allow-Origin"] = origin
        elif origin:
            return response
        else:
            response.headers["Access-Control-Allow-Origin"] = "*"
    else:
        response.headers["Access-Control-Allow-Origin"] = "*"
    response.headers["Access-Control-Allow-Methods"] = "GET, POST, OPTIONS"
    response.headers["Access-Control-Allow-Headers"] = "Content-Type"
    response.headers["Vary"] = "Origin"
    return response


@app.route("/livez")
def livez():
    """Liveness: sadece surecin ayakta oldugunu gosterir."""
    return {"status": "ok", "check": "livez"}, 200


@app.route("/readyz")
def readyz():
    """Readiness: kritik model dosyalari hazir mi? Eksik -> 503."""
    checks = {}
    critical_ok = True
    model_files = {
        "tip_a": "output/models/model_TIP_A.joblib",
        "tip_b": "output/models/model_TIP_B.joblib",
        "tip_c": "output/models/model_TIP_C.joblib",
        "feature_lists": "output/models/feature_lists.json",
        "debiased": "output/counterfactual/debiased_model.joblib",
    }
    for name, rel in model_files.items():
        ok = Path(rel).exists()
        checks[name] = "ok" if ok else "missing"
        if not ok:
            critical_ok = False
    cal_ok = Path("output/calibrated_models/calibrated_model.joblib").exists()
    checks["calibrated_model"] = "ok" if cal_ok else "missing(optional)"
    checks["registry"] = "ok" if HAS_REGISTRY else "unavailable"
    status = "ready" if critical_ok else "not_ready"
    code = 200 if critical_ok else 503
    return {"status": status, "checks": checks}, code


@app.route("/healthz")
def healthz():
    """Geriye donuk uyumluluk: liveness."""
    return {"status": "ok"}, 200


# ============================================================
# Guvenlik: hafif rate limiting + guvenli hata yaniti
# ============================================================
_RATE_WINDOW = 60.0
_RATE_MAX = int(os.environ.get("API_RATE_LIMIT", "120"))
_RATE_HITS = {}
_RATE_LOCK = threading.Lock()


def _rate_limited(remote_addr):
    if _RATE_MAX <= 0:
        return False
    now = _time.time()
    with _RATE_LOCK:
        window = _RATE_HITS.get(remote_addr)
        if not window or now - window[0] > _RATE_WINDOW:
            _RATE_HITS[remote_addr] = [now, 1]
            return False
        window[1] += 1
        return window[1] > _RATE_MAX


@app.before_request
def _limit_requests():
    if not request.path.startswith("/api/"):
        return None
    if request.path in ("/api/model/registry", "/api/model/metrics"):
        return None
    remote = request.remote_addr or "?"
    if _rate_limited(remote):
        return jsonify({
            "error": "Cok fazla istek. Kisa sure sonra tekrar deneyin."
        }), 429


@app.errorhandler(500)
def _safe_500(e):
    app.logger.exception("Uygulama hatasi (%s)", request.path)
    return jsonify({
        "error": "Sunucu hatasi.",
        "hint": "Ayrintilar sunucu loglarinda.",
    }), 500


# ============================================================
# Flutter Web Serve
# ============================================================
FLUTTER_BUILD_DIR = (Path(__file__).parent / "mobile_app" / "build" / "web").resolve()
print(f"  Flutter build: {FLUTTER_BUILD_DIR} (exists={FLUTTER_BUILD_DIR.exists()})")

@app.route("/")
def flutter_root():
    """Serve Flutter web index.html."""
    if not FLUTTER_BUILD_DIR.exists():
        return jsonify({"error": "Flutter build not found",
                        "expected": str(FLUTTER_BUILD_DIR)}), 500
    return send_from_directory(str(FLUTTER_BUILD_DIR), "index.html")


_FLUTTER_ROOT_FILES = {
    "main.dart.js", "flutter.js", "flutter_bootstrap.js",
    "flutter_service_worker.js", "manifest.json",
    "favicon.png", "version.json",
}

@app.route("/<path:filename>")
def flutter_root_file(filename):
    """Serve Flutter root-level asset files (whitelist only)."""
    if filename in _FLUTTER_ROOT_FILES:
        return send_from_directory(str(FLUTTER_BUILD_DIR), filename)
    from flask import abort
    abort(404)


@app.route("/assets/<path:filename>")
def flutter_assets(filename):
    """Serve Flutter assets directory."""
    return send_from_directory(str(FLUTTER_BUILD_DIR / "assets"), filename)


@app.route("/canvaskit/<path:filename>")
def flutter_canvaskit(filename):
    """Serve Flutter canvaskit binaries."""
    return send_from_directory(str(FLUTTER_BUILD_DIR / "canvaskit"), filename)


@app.route("/icons/<path:filename>")
def flutter_icons(filename):
    """Serve Flutter icons."""
    return send_from_directory(str(FLUTTER_BUILD_DIR / "icons"), filename)


@app.errorhandler(404)
def flutter_spa_fallback(_e):
    """SPA fallback: unknown paths (except /api/*) get Flutter index.html."""
    from flask import request
    if request.path.startswith("/api/") or request.path.startswith("/healthz"):
        return jsonify({"error": "Not found", "path": request.path}), 404
    if not FLUTTER_BUILD_DIR.exists():
        return jsonify({"error": "Flutter build not found"}), 500
    return send_from_directory(str(FLUTTER_BUILD_DIR), "index.html")

MODEL_DIR = Path("output/models")

sys.path.insert(0, "scripts")
try:
    from isc_fetch_v2 import fetch_and_analyze as isc_fetch_analyze
    HAS_ISC = True
except Exception:
    HAS_ISC = False

try:
    from omori_utsu import fit_omori as omori_fit_func
    HAS_OMORI = True
except Exception:
    HAS_OMORI = False


# =========================================================
# YARDIMCI
# =========================================================

def clean_nans(obj):
    if isinstance(obj, dict):
        return {k: clean_nans(v) for k, v in obj.items()}
    if isinstance(obj, list):
        return [clean_nans(v) for v in obj]
    if isinstance(obj, float):
        if np.isnan(obj) or np.isinf(obj):
            return None
    return obj


def haversine_km(lat1, lon1, lat2, lon2):
    lat1, lon1, lat2, lon2 = map(math.radians, [lat1, lon1, lat2, lon2])
    dlat, dlon = lat2 - lat1, lon2 - lon1
    a = math.sin(dlat / 2) ** 2 + math.cos(lat1) * math.cos(lat2) * math.sin(dlon / 2) ** 2
    return 6371.0 * 2 * math.asin(math.sqrt(a))


from risk_scoring import add_derived, predict_risk, risk_level

# =========================================================
# GENISLETILMIS BOLGE VERITABANI
# =========================================================

try:
    from zone_database import get_all_zones, compute_segment_risk
    KNOWN_ZONES = get_all_zones()
    print(f"  Bolge DB: {len(KNOWN_ZONES)} bolge yuklendi")
except Exception:
    KNOWN_ZONES = {}


def get_zone_context(lat, lon):
    best = None
    best_dist = 999999
    for key, z in KNOWN_ZONES.items():
        d = haversine_km(lat, lon, z["lat"], z["lon"])
        if d < best_dist and d < 500:
            best = dict(z)
            best["key"] = key
            best_dist = d
    return best


def compute_poisson_probability(recurrence_years, years_since_last):
    lam = 1.0 / recurrence_years
    probs = {}
    for window in [1, 5, 10, 30, 50]:
        probs[f"{window}y"] = round((1 - math.exp(-lam * window)) * 100, 1)

    ratio = years_since_last / recurrence_years
    if ratio > 0.5:
        phase = "GEC"
    elif ratio > 0.3:
        phase = "ORTA"
    else:
        phase = "ERKEN"

    return probs, phase, ratio


def build_explanation(result, feats, meta, zone):
    score = result["risk_score"]
    level = result["risk_level"]
    pt = result["pattern_type"]
    conf = result["confidence"]

    lines = []
    lines.append(f"SONUC: {level} ({score*100:.1f}%)")
    lines.append("")

    if level == "KRITIK":
        lines.append("Model cok guclu oncu benzerligi goruyor.")
    elif level == "YUKSEK":
        lines.append("Belirgin anormallik var, dikkatli izleme onerilir.")
    elif level == "ORTA":
        lines.append("Bazi oncu sinyaller mevcut, ama cok guclu degil.")
    elif level == "DIKKAT":
        lines.append("Sinirda bir durum. Anormallikler var ama tam alarm degil.")
    else:
        lines.append("Belirgin guclu oncu oruntu yok. Bu guvenli demek degildir.")

    lines.append("")
    lines.append(f"Guven skoru: {conf}")
    if result.get("confidence_issues"):
        lines.append("Guven sorunlari: " + ", ".join(result["confidence_issues"]))
    lines.append("")

    if pt == "TIP_A":
        lines.append("Sablon: AKTIVASYON")
        lines.append("Son donemde aktivite artis egiliminde.")
    elif pt == "TIP_B":
        lines.append("Sablon: SISMİK SESSIZLIK")
        lines.append("Son donemde aktivite azalmis, fay kilitleniyor olabilir.")
    else:
        lines.append("Sablon: BELIRSIZ")
        lines.append("Yeterli veya net oruntu yok.")

    lines.append("")

    qr = feats.get("quiescence_ratio")
    if qr is not None:
        if qr < 0.5:
            lines.append(f"Quiescence: son 1 yilda aktivite % {round((1-qr)*100)} azalma")
        elif qr > 1.5:
            lines.append(f"Quiescence: son 1 yilda aktivite % {round((qr-1)*100)} artis")

    b1 = feats.get("w1_b_value")
    b3 = feats.get("w3_b_value")
    if b1 is not None and b3 is not None:
        if b3 > b1:
            lines.append(f"b-degeri dususu: {b3:.2f} -> {b1:.2f}")
        else:
            lines.append(f"b-degeri yukselisi: {b3:.2f} -> {b1:.2f}")

    if zone:
        lines.append("")
        lines.append(f"Bolge: {zone['name']}")
        lines.append(f"Fay: {zone['fault_name']} ({zone['fault_type']})")
        lines.append(f"Beklenen buyukluk: Mw {zone['expected_mw']}")
        lines.append(f"Son buyuk deprem: {zone['last_major']} (Mw {zone['last_major_mw']})")

        try:
            last_dt = datetime.strptime(zone["last_major"], "%Y-%m-%d")
            years_since = (datetime.utcnow() - last_dt).days / 365.25
            probs, phase, ratio = compute_poisson_probability(
                zone["recurrence_years"], years_since
            )
            lines.append(f"Gecen sure: {years_since:.1f} yil")
            lines.append(f"Tarihsel tekrar: ~{zone['recurrence_years']} yil")
            lines.append(f"Faz: {phase} (oran={ratio:.2f})")
            lines.append("")
            lines.append("Istatistiksel olasiliklar (Poisson):")
            lines.append(f"  1 yil  : %{probs['1y']}")
            lines.append(f"  5 yil  : %{probs['5y']}")
            lines.append(f"  10 yil : %{probs['10y']}")
            lines.append(f"  30 yil : %{probs['30y']}")
        except Exception:
            pass

    lines.append("")
    lines.append("NOT: Bu bir deprem tahmini degildir. Bu sistem sadece anormal sismik oruntuleri tespit eder.")

    return "\n".join(lines)


# =========================================================
# VERI CEKME
# =========================================================

# =========================================================
# ONBELLEK
# =========================================================

# =========================================================
# QUERY CACHE
# =========================================================

_QUERY_CACHE = {}
_QUERY_CACHE_TTL = 6 * 3600  # 6 saat


def _query_cache_key(lat, lon, radius_km, min_mag, ref_date):
    return f"{lat:.3f}_{lon:.3f}_{radius_km}_{min_mag}_{ref_date or 'now'}"


def fetch_best(lat, lon, radius_km=300, min_mag=2.5, ref_date=None):
    """
    ISC+USGS hibrit, cache destekli.
    Aynı sorgu tekrar gelirse direkt RAM cache'ten dön.
    """
    import time

    key = _query_cache_key(lat, lon, radius_km, min_mag, ref_date)
    now_ts = time.time()

    # 1) RAM cache kontrol
    if key in _QUERY_CACHE:
        ts, feats, meta = _QUERY_CACHE[key]
        if ref_date or (now_ts - ts) < _QUERY_CACHE_TTL:
            meta2 = dict(meta)
            meta2["cache"] = True
            meta2["cache_age_sec"] = int(now_ts - ts)
            return feats, meta2

    # 2) ISC+USGS dene
    if HAS_ISC:
        try:
            # isc_fetch_v2 cache kullanabilsin diye sentetik event_id ver
            synthetic_id = (
                f"live_{lat:.3f}_{lon:.3f}_{radius_km}_{min_mag}_{ref_date or 'now'}"
                .replace("-", "m")
                .replace(".", "p")
            )

            feats, meta, err = isc_fetch_analyze(
                lat, lon,
                radius_km=radius_km,
                min_mag=min_mag,
                ref_date=ref_date,
                event_id=synthetic_id,
                use_cache=True
            )

            if feats is not None:
                meta = dict(meta)
                meta["cache"] = False
                _QUERY_CACHE[key] = (now_ts, feats, meta)
                return feats, meta

        except Exception as e:
            print(f"ISC hata -> fallback USGS: {e}")

    # 3) USGS fallback
    end = datetime.strptime(ref_date, "%Y-%m-%d") if ref_date else datetime.utcnow()
    start = end - timedelta(days=1095)

    url = "https://earthquake.usgs.gov/fdsnws/event/1/query"
    params = {
        "format": "geojson",
        "starttime": start.strftime("%Y-%m-%dT%H:%M:%S"),
        "endtime": end.strftime("%Y-%m-%dT%H:%M:%S"),
        "latitude": lat,
        "longitude": lon,
        "maxradiuskm": radius_km,
        "minmagnitude": min_mag,
        "orderby": "time-asc",
        "limit": 10000,
    }

    resp = requests.get(url, params=params, timeout=30)
    resp.raise_for_status()
    data = resp.json()

    fs = data.get("features", [])
    if not fs:
        return None, "Veri bulunamadi"

    recs = []
    for f in fs:
        p, g = f["properties"], f["geometry"]["coordinates"]
        recs.append({
            "time": datetime.utcfromtimestamp(p["time"] / 1000),
            "magnitude": p.get("mag"),
            "depth_km": g[2],
            "lat": g[1],
            "lon": g[0],
            "source": "USGS"
        })

    df = pd.DataFrame(recs).dropna(subset=["time", "magnitude"])
    if len(df) == 0:
        return None, "Veri bulunamadi"

    df["days"] = (end - df["time"]).dt.total_seconds() / 86400.0
    w1 = df[df["days"] <= 365]
    w2 = df[(df["days"] > 365) & (df["days"] <= 730)]
    w3 = df[df["days"] > 730]
    c0, c1, c2 = len(w1), len(w2), len(w3)

    def bv(m):
        m = np.array(m)
        m = m[np.isfinite(m)]
        if len(m) < 15:
            return None
        mc = np.min(m)
        d = np.mean(m) - (mc - 0.025)
        return round(np.log10(np.e) / d, 4) if d > 0 else None

    n90 = len(w1[w1["days"] <= 90])
    n275 = len(w1[(w1["days"] > 90) & (w1["days"] <= 365)])
    accel = round((n90 / 90.0) / (n275 / 275.0), 3) if n275 > 0 else None

    feats = {
        "count_0_1y": c0,
        "count_1_2y": c1,
        "count_2_3y": c2,
        "accel_90d": accel,
        "w1_b_value": bv(w1["magnitude"].values),
        "w3_b_value": bv(df["magnitude"].values),
        "w1_max_mw": float(w1["magnitude"].max()) if len(w1) > 0 else None,
        "w1_mean_mw": float(w1["magnitude"].mean()) if len(w1) > 0 else None,
        "w3_max_mw": float(df["magnitude"].max()),
        "w3_mean_mw": float(df["magnitude"].mean()),
        "w1_mean_dist_km": 100,
        "w3_mean_dist_km": 130,
        "w1_mean_depth_km": float(w1["depth_km"].mean()) if len(w1) > 0 else None,
        "w3_mean_depth_km": float(df["depth_km"].mean()),
        "w1_n_events": c0,
        "w3_n_events": len(df),
        "monthly_slope_36m": 0,
        "w1_std_mw": float(w1["magnitude"].std()) if len(w1) > 1 else 0.5,
        "w1_std_dist_km": 50,
        "w1_std_depth_km": 10,
        "w1_migration_slope_km_day": 0,
        "w3_migration_slope_km_day": 0,
        "z_rate_1y": 0,
        "z_rate_3y": 0,
        "z_b_value_1y": 0,
        "z_b_value_3y": 0,
        "z_max_mw_1y": 0,
        "z_depth_1y": 0,
        "z_dist_1y": 0,
    }

    meta = {
        "n_total": len(df),
        "mc": round(float(df["magnitude"].min()), 1),
        "n_above_mc": len(df),
        "source": "USGS",
        "cache": False,
    }

    _QUERY_CACHE[key] = (now_ts, feats, meta)
    return feats, meta


# =========================================================
# MODEL YUKLE
# =========================================================

def load_models():
    models = {}
    feature_lists = {}

    fl_path = MODEL_DIR / "feature_lists.json"
    if not fl_path.exists():
        print("  HATA: feature_lists.json bulunamadi")
        return models, feature_lists

    with open(fl_path, "r", encoding="utf-8") as f:
        feature_lists = json.load(f)

    # Tip bazli modeller
    for pt in ["TIP_A", "TIP_B", "TIP_C"]:
        p = MODEL_DIR / f"model_{pt}.joblib"
        if p.exists():
            models[pt] = (joblib.load(p), feature_lists.get(pt, []))

    # Kalibre edilmis model
    cal_path = Path("output/calibrated_models/calibrated_model.joblib")
    cal_feat_path = Path("output/calibrated_models/calibrated_features.json")

    if cal_path.exists():
        try:
            cal_model = joblib.load(cal_path)

            if cal_feat_path.exists():
                with open(cal_feat_path, "r", encoding="utf-8") as f:
                    cal_feats = json.load(f)
            else:
                cal_feats = feature_lists.get("TIP_A", [])

            models["CALIBRATED"] = (cal_model, cal_feats)
            print(f"  Kalibre model yuklendi: ECE=0.018 | features={len(cal_feats)}")
        except Exception as e:
            print(f"  Kalibre model yuklenemedi: {e}")

    return models, feature_lists


MODELS, FL = load_models()

# =========================================================
# ROUTES
# =========================================================

from flask import send_file, send_from_directory

@app.route("/legacy")
def index():
    return send_from_directory("templates", "index.html")

@app.route("/api/predict", methods=["POST"])
def api_predict():
    try:
        f = request.get_json(force=True)
        result = predict_risk(f, MODELS, FL)
        return jsonify(clean_nans(result))
    except Exception as e:
        return jsonify({"error": str(e)}), 500


@app.route("/api/realtime", methods=["POST"])
def api_realtime():
    try:
        b = request.get_json(force=True)
        lat = float(b["lat"])
        lon = float(b["lon"])
        feats, meta = fetch_best(
            lat, lon,
            float(b.get("radius_km", 300)),
            float(b.get("min_mag", 2.5))
        )
        if feats is None:
            return jsonify({"error": meta}), 400

        result = predict_risk(feats, MODELS, FL)
        result["meta"] = meta
        result["features"] = feats
        zone = get_zone_context(lat, lon)
        result["explanation"] = build_explanation(result, feats, meta, zone)

        return jsonify(clean_nans(result))
    except Exception as e:
        return jsonify({"error": str(e)}), 500


@app.route("/api/historical", methods=["POST"])
def api_historical():
    try:
        b = request.get_json(force=True)
        lat = float(b["lat"])
        lon = float(b["lon"])
        ref_date = b.get("ref_date")
        if not ref_date:
            return jsonify({"error": "ref_date gerekli"}), 400

        feats, meta = fetch_best(
            lat, lon,
            float(b.get("radius_km", 300)),
            float(b.get("min_mag", 2.5)),
            ref_date=ref_date
        )
        if feats is None:
            return jsonify({"error": meta}), 400

        result = predict_risk(feats, MODELS, FL)
        result["meta"] = meta
        result["features"] = feats
        zone = get_zone_context(lat, lon)
        result["explanation"] = build_explanation(result, feats, meta, zone)

        return jsonify(clean_nans(result))
    except Exception as e:
        return jsonify({"error": str(e)}), 500


@app.route("/api/catalog")
def api_catalog():
    """Return raw USGS ComCat events for a coordinate-filtered time window.

    This endpoint is intentionally separate from the model feature pipeline:
    it exposes observed catalogue records and their source, not synthetic or
    model-generated time series.
    """
    try:
        lat = float(request.args.get("lat", "nan"))
        lon = float(request.args.get("lon", "nan"))
        radius_km = float(request.args.get("radius_km", 300))
        min_mag = float(request.args.get("min_mag", 2.5))

        if not (-90 <= lat <= 90) or not (-180 <= lon <= 180):
            return jsonify({"error": "lat/lon araligi gecersiz"}), 400
        if not (1 <= radius_km <= 2000):
            return jsonify({"error": "radius_km 1-2000 araliginda olmali"}), 400
        if not (-2 <= min_mag <= 10):
            return jsonify({"error": "min_mag -2 ile 10 araliginda olmali"}), 400

        def parse_utc(value):
            parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
            if parsed.tzinfo is None:
                parsed = parsed.replace(tzinfo=timezone.utc)
            return parsed.astimezone(timezone.utc)

        end_raw = request.args.get("endtime")
        start_raw = request.args.get("starttime")
        end_time = parse_utc(end_raw) if end_raw else datetime.now(timezone.utc)
        start_time = (
            parse_utc(start_raw)
            if start_raw
            else end_time - timedelta(days=365)
        )
        if start_time >= end_time:
            return jsonify({"error": "starttime, endtime degerinden once olmali"}), 400
        if (end_time - start_time).total_seconds() > 1095 * 86400:
            return jsonify({"error": "Tek sorgu en fazla 1095 gun kapsayabilir"}), 400

        limit = min(max(int(request.args.get("limit", 20000)), 1), 20000)
        url = "https://earthquake.usgs.gov/fdsnws/event/1/query"
        params = {
            "format": "geojson",
            "starttime": start_time.isoformat(),
            "endtime": end_time.isoformat(),
            "latitude": lat,
            "longitude": lon,
            "maxradiuskm": radius_km,
            "minmagnitude": min_mag,
            "orderby": "time-asc",
            "limit": limit,
        }
        response = requests.get(url, params=params, timeout=45)
        response.raise_for_status()
        payload = response.json()
        features = payload.get("features", []) if isinstance(payload, dict) else []

        events = []
        for feature in features:
            if not isinstance(feature, dict):
                continue
            properties = feature.get("properties") or {}
            geometry = feature.get("geometry") or {}
            coordinates = geometry.get("coordinates") or []
            if len(coordinates) < 2 or properties.get("time") is None:
                continue
            timestamp = datetime.fromtimestamp(
                float(properties["time"]) / 1000.0,
                tz=timezone.utc,
            )
            events.append({
                "id": feature.get("id"),
                "time": timestamp.isoformat(),
                "magnitude": properties.get("mag"),
                "magnitude_type": properties.get("magType"),
                "place": properties.get("place"),
                "longitude": coordinates[0],
                "latitude": coordinates[1],
                "depth_km": coordinates[2] if len(coordinates) > 2 else None,
                "source": "USGS ComCat",
            })

        return jsonify(clean_nans({
            "ok": True,
            "source": "USGS ComCat FDSN Event API",
            "query": {
                "latitude": lat,
                "longitude": lon,
                "radius_km": radius_km,
                "min_magnitude": min_mag,
                "starttime": start_time.isoformat(),
                "endtime": end_time.isoformat(),
                "limit": limit,
            },
            "event_count": len(events),
            "truncated": len(features) >= limit,
            "events": events,
        }))
    except (TypeError, ValueError) as e:
        return jsonify({"error": f"Gecersiz katalog parametresi: {e}"}), 400
    except requests.RequestException as e:
        app.logger.warning("USGS catalog request failed: %s", e)
        return jsonify({"error": "USGS katalog servisine ulasilamadi"}), 502
    except Exception as e:
        app.logger.exception("api_catalog failed")
        return jsonify({"error": "Katalog verisi islenemedi", "type": type(e).__name__}), 500


@app.route("/api/zones")
def api_zones():
    return jsonify(clean_nans(KNOWN_ZONES))


@app.route("/api/status")
def api_status():
    """System status with contextualized model metrics from registry."""
    base_status = {
        "status": "ok",
        "version": "4.0",
        "models": list(MODELS.keys()),
        "isc_enabled": HAS_ISC,
        "calibrated": Path("output/calibrated_models/calibrated_model.joblib").exists(),
    }
    
    if HAS_REGISTRY:
        try:
            registry = get_registry()
            model_summary = registry.get_validation_summary("seismopattern_v1")
            if "error" not in model_summary:
                # Provide contextualized metrics grouped by validation method
                base_status["model_registry"] = {
                    "model_id": model_summary["model_id"],
                    "version": model_summary["version"],
                    "description": model_summary["description"],
                    "validation_metrics": model_summary["validation_by_method"],
                    "calibration": model_summary["calibration"],
                    "limitations_count": len(model_summary["limitations"]),
                    "artifacts_count": len(model_summary["artifacts"]),
                    "note": "Metrics are validation-method-specific. Do not compare across methods without context. See /api/model/registry for full provenance."
                }
            else:
                base_status["model_registry"] = {"error": model_summary["error"]}
        except Exception as e:
            base_status["model_registry"] = {"error": f"Registry load failed: {e}"}
    else:
        # Fallback: indicate registry unavailable
        base_status["model_registry"] = {"error": "Model registry not available"}
    
    return jsonify(clean_nans(base_status))


@app.route("/api/model/registry")
def api_model_registry():
    """Full model registry with complete provenance and validation context."""
    if not HAS_REGISTRY:
        return jsonify({"error": "Model registry not available"}), 503
    
    try:
        registry = get_registry()
        model_id = request.args.get("model_id", "seismopattern_v1")
        summary = registry.get_validation_summary(model_id)
        if "error" in summary:
            return jsonify(summary), 404
        return jsonify(clean_nans(summary))
    except Exception as e:
        return jsonify({"error": f"Registry error: {e}"}), 500


@app.route("/api/model/metrics")
def api_model_metrics():
    """Contextualized metrics for a specific validation method."""
    if not HAS_REGISTRY:
        return jsonify({"error": "Model registry not available"}), 503
    
    try:
        registry = get_registry()
        model_id = request.args.get("model_id", "seismopattern_v1")
        method = request.args.get("method")  # e.g., "5-fold-cv", "temporal-split", "leave-region-out", "independent-benchmark"
        metrics = registry.get_contextual_metrics(model_id, method)
        if "error" in metrics:
            return jsonify(metrics), 404
        return jsonify(clean_nans(metrics))
    except Exception as e:
        return jsonify({"error": f"Registry error: {e}"}), 500


# =========================================================
# FAY BILGISI
# =========================================================

try:
    from fault_distance import get_fault_info_for_app, get_fault_db
    _fdb = get_fault_db()
    HAS_FAULTS = len(_fdb.faults) > 0
except Exception:
    HAS_FAULTS = False
    _fdb = None


@app.route("/api/faults")
def api_faults():
    try:
        lat = float(request.args.get("lat", 0))
        lon = float(request.args.get("lon", 0))
        if lat == 0 and lon == 0:
            return jsonify({"error": "lat ve lon gerekli"}), 400
        if not HAS_FAULTS:
            return jsonify({"error": "Fay veritabani yuklu degil"}), 500
        info = get_fault_info_for_app(lat, lon)
        return jsonify(clean_nans(info))
    except Exception as e:
        return jsonify({"error": str(e)}), 500
    
# =========================================================
# COULOMB STRES
# =========================================================

try:
    from coulomb_simple import compute_cff_for_app
    HAS_CFF = True
except Exception:
    HAS_CFF = False


@app.route("/api/cff")
def api_cff():
    try:
        lat = float(request.args.get("lat", 0))
        lon = float(request.args.get("lon", 0))
        ref = request.args.get("ref_date")
        if lat == 0 and lon == 0:
            return jsonify({"error": "lat ve lon gerekli"}), 400
        if not HAS_CFF:
            return jsonify({"error": "CFF modulu yuklu degil"}), 500
        result = compute_cff_for_app(lat, lon, ref)
        return jsonify(clean_nans(result))
    except Exception as e:
        return jsonify({"error": str(e)}), 500
    
# =========================================================
# GPS VELOCITY
# =========================================================

try:
    from gps_velocity import get_gps_info_for_app, get_gps_db
    _gps_db = get_gps_db()
    HAS_GPS = len(_gps_db.stations) > 0
except Exception:
    HAS_GPS = False
    _gps_db = None


@app.route("/api/gps")
def api_gps():
    try:
        lat = float(request.args.get("lat", 0))
        lon = float(request.args.get("lon", 0))
        if lat == 0 and lon == 0:
            return jsonify({"error": "lat ve lon gerekli"}), 400
        if not HAS_GPS:
            return jsonify({"error": "GPS veritabani yuklu degil"}), 500
        info = get_gps_info_for_app(lat, lon)
        return jsonify(clean_nans(info))
    except Exception as e:
        return jsonify({"error": str(e)}), 500


# =========================================================
# BIRLESIK JEODINAMIK OZET
# =========================================================

@app.route("/api/geodynamic")
def api_geodynamic():
    """
    Birlesik jeodinamik + dual risk + hazard ozeti.
    Tek sorguda tum katmanlari toplar.
    Hedef: ISC cache'li sorgularda <3 saniye.
    """
    t0 = _time.time()

    try:
        lat = float(request.args.get("lat", 0))
        lon = float(request.args.get("lon", 0))
        ref = request.args.get("ref_date")
        if lat == 0 and lon == 0:
            return jsonify({"error": "lat ve lon gerekli"}), 400

        result = {"lat": lat, "lon": lon, "ref_date": ref}

        # 1. Sismik risk (ISC+USGS, cache'li)
        feats, meta = fetch_best(lat, lon, 300, 2.5, ref_date=ref)
        if feats:
            risk = predict_risk(feats, MODELS, FL)
            result["seismic"] = risk
            result["seismic"]["meta"] = meta
        else:
            result["seismic"] = {"error": "Veri alinamadi"}

        # 2. Quality-adjusted short-term
        if HAS_QAR and feats:
            try:
                from quality_adjusted_risk import compute_quality_adjusted_from_data
                qar = compute_quality_adjusted_from_data(
                    lat=lat, lon=lon, feats=feats, meta=meta, ref_date=ref
                )
                result["quality_adjusted"] = {
                    "valid": qar.get("valid", False),
                    "status": qar.get("status"),
                    "error": qar.get("error"),
                    "st_raw": qar.get("st_raw"),
                    "st_debiased": qar.get("st_debiased"),
                    "st_adjusted": qar.get("st_adjusted"),
                    "st_adjusted_level": qar.get("st_adjusted_level"),
                    "confidence": qar.get("confidence"),
                    "data_quality": qar.get("data_quality"),
                    "tectonic_class": qar.get("tectonic_class"),
                    "quality_penalty": qar.get("quality_penalty"),
                    "tectonic_penalty": qar.get("tectonic_penalty"),
                    "calibration_applied": qar.get("calibration_applied"),
                    "pipeline_version": qar.get("pipeline_version"),
                    "claim_scope": qar.get("claim_scope"),
                }
            except Exception:
                result["quality_adjusted"] = {
                    "valid": False,
                    "status": "ERROR",
                    "error": "Quality-adjusted risk hesaplanamadi.",
                }

        # 3. Fay bilgisi (cache'li, hızlı)
        if HAS_FAULTS:
            try:
                result["faults"] = get_fault_info_for_app(lat, lon)
            except Exception:
                pass

        # 4. CFF (hesaplama, orta hız)
        if HAS_CFF:
            try:
                cff = compute_cff_for_app(lat, lon, ref)
                result["cff"] = {
                    "cff_total": cff.get("cff_total"),
                    "cff_n_sources": cff.get("cff_n_sources"),
                    "cff_nearest_source_km": cff.get("cff_nearest_source_km"),
                }
            except Exception:
                pass

        # 5. GPS (cache'li, hızlı)
        if HAS_GPS:
            try:
                gps = get_gps_info_for_app(lat, lon)
                result["gps"] = {
                    "gps_mean_vh_mm_yr": gps.get("gps_mean_vh_mm_yr"),
                    "gps_strain_rate": gps.get("gps_strain_rate"),
                    "gps_nearest_site": gps.get("gps_nearest_site"),
                    "gps_nearest_dist_km": gps.get("gps_nearest_dist_km"),
                }
            except Exception:
                pass

        # 6. NLP (cache'li, hızlı)
        if HAS_NLP:
            try:
                nlp = get_nlp_info_for_app(lat, lon)
                result["nlp"] = nlp.get("summary")
            except Exception:
                pass

        # 7. Bölge bağlamı
        zone = get_zone_context(lat, lon)
        if zone:
            result["zone"] = {
                "name": zone.get("name"),
                "fault_name": zone.get("fault_name"),
                "expected_mw": zone.get("expected_mw"),
                "last_major": zone.get("last_major"),
                "last_major_mw": zone.get("last_major_mw"),
                "population_risk": zone.get("population_risk"),
            }

            try:
                last_dt = datetime.strptime(zone["last_major"], "%Y-%m-%d")
                yrs = (datetime.utcnow() - last_dt).days / 365.25
                probs, phase, ratio = compute_poisson_probability(
                    zone["recurrence_years"], yrs
                )
                result["zone"]["years_since"] = round(yrs, 1)
                result["zone"]["phase"] = phase
                result["zone"]["poisson"] = probs
            except Exception:
                pass

        # 8. Hazard skorları (hesaplama, hızlı)
        if HAS_HAZARD_API and zone:
            try:
                from survival_hazard_model import compute_long_term_score, compute_hazard_scores
                lt = compute_long_term_score(zone, lat=lat, lon=lon)
                result["long_term"] = {
                    "score": lt.get("score"),
                    "level": lt.get("level"),
                    "factors": lt.get("factors", [])[:4],
                }

                st_for_hz = result.get("quality_adjusted") or {"valid": False}
                hz = compute_hazard_scores(
                    zone=zone,
                    long_term=lt,
                    short_term=st_for_hz,
                    cff_info=result.get("cff"),
                    nlp_info=result.get("nlp"),
                )
                if hz.get("valid", True) and "30d" in hz:
                    result["hazards"] = {
                        "valid": True,
                        "claim_scope": hz.get("claim_scope"),
                        "note": hz.get("note"),
                        "30d": hz.get("30d"),
                        "90d": hz.get("90d"),
                        "1y": hz.get("1y"),
                        "5y": hz.get("5y"),
                        "multiplier": hz.get("total_multiplier"),
                    }
                else:
                    result["hazards"] = {
                        "valid": False,
                        "status": hz.get("status", "UNAVAILABLE"),
                        "error": "Kisa vadeli skor olmadan hazard uretilmedi.",
                    }
            except Exception:
                pass

        # 9. Açıklama
        result["explanation"] = build_explanation(
            result.get("seismic", {}),
            feats or {},
            meta or {},
            zone
        )

        # Süre
        elapsed = round(_time.time() - t0, 2)
        result["elapsed_seconds"] = elapsed

        return jsonify(clean_nans(result))

    except Exception as e:
        return jsonify({"error": str(e)}), 500


def build_geodynamic_summary(data):
    """Tum katmanlardan birlesik yorum olustur."""
    lines = []
    risk_factors = 0
    total_factors = 0

    # Sismik
    seismic = data.get("seismic", {})
    if not seismic.get("error"):
        score = seismic.get("risk_score", 0)
        level = seismic.get("risk_level", "?")
        pt = seismic.get("pattern_type", "?")
        lines.append(f"SISMIK ANALIZ: {level} ({score*100:.1f}%)")
        lines.append(f"  Sablon: {pt}")
        if seismic.get("interpretation"):
            lines.append(f"  {seismic['interpretation']}")
        total_factors += 1
        if score >= 0.30:
            risk_factors += 1

    # Fay
    faults = data.get("faults", {})
    ff = faults.get("features", {})
    if ff and not faults.get("error"):
        dist = ff.get("nearest_fault_dist_km")
        name = ff.get("nearest_fault_name", "?")
        ftype = ff.get("nearest_fault_type", "?")
        n300 = ff.get("n_faults_within_300km", 0)
        lines.append("")
        lines.append(f"FAY BILGISI:")
        lines.append(f"  En yakin fay: {name} ({dist} km)")
        lines.append(f"  Fay tipi: {ftype}")
        lines.append(f"  300 km icinde {n300} fay segmenti")
        total_factors += 1
        if dist is not None and dist < 30:
            risk_factors += 1
            lines.append(f"  UYARI: Fay cok yakin ({dist} km)")

    # CFF
    cff = data.get("coulomb", {})
    if not cff.get("error"):
        cff_total = cff.get("cff_total", 0)
        n_src = cff.get("cff_n_sources", 0)
        lines.append("")
        lines.append(f"COULOMB STRES:")
        lines.append(f"  Toplam CFF: {cff_total:.6f} bar ({n_src} kaynak)")
        total_factors += 1
        if cff_total > 0.1:
            risk_factors += 1
            lines.append(f"  UYARI: Yuksek stres transferi ({cff_total:.4f} bar)")
        elif cff_total > 0.01:
            lines.append(f"  Orta seviye stres transferi")
        else:
            lines.append(f"  Dusuk stres transferi")

    # GPS
    gps = data.get("gps", {})
    if not gps.get("error") and gps:
        vh = gps.get("gps_mean_vh_mm_yr")
        strain = gps.get("gps_strain_rate")
        n_st = gps.get("gps_n_stations", 0)
        nearest = gps.get("gps_nearest_site", "?")
        nearest_d = gps.get("gps_nearest_dist_km")
        lines.append("")
        lines.append(f"GPS DEFORMASYON:")
        lines.append(f"  {n_st} istasyon, en yakin: {nearest} ({nearest_d} km)")
        if vh is not None:
            lines.append(f"  Ort. yatay hiz: {vh} mm/yil")
        if strain is not None:
            lines.append(f"  Strain rate: {strain}")
        total_factors += 1
        if vh is not None and vh > 25:
            risk_factors += 1
            lines.append(f"  UYARI: Yuksek deformasyon hizi ({vh} mm/yil)")

    # Bolge
    zone = data.get("zone", {})
    if zone:
        lines.append("")
        lines.append(f"BOLGE BAGLAMI:")
        lines.append(f"  {zone.get('name', '?')}")
        lines.append(f"  Son buyuk deprem: {zone.get('last_major','?')} "
                     f"(Mw {zone.get('last_major_mw','?')})")
        ys = zone.get("years_since")
        if ys:
            lines.append(f"  Gecen sure: {ys} yil")
            lines.append(f"  Faz: {zone.get('phase','?')} "
                         f"(oran: {zone.get('cycle_ratio','?')})")
        poisson = zone.get("poisson", {})
        if poisson:
            lines.append(f"  Poisson olasiliklari:")
            for k, v in poisson.items():
                lines.append(f"    {k}: %{v}")

    # NLP tarihsel
    if HAS_NLP:
        try:
            nlp = get_nlp_info_for_app(data.get("lat", 0), data.get("lon", 0))
            hist = nlp.get("historical", [])
            if hist:
                lines.append("")
                lines.append("TARIHSEL ONCU KAYITLARI:")
                for h in hist[:3]:
                    lines.append(f"  {h['event']} ({h['distance_km']} km)")
                    for p in h["precursors"]:
                        lines.append(f"    [{p['type']}] {p['detail']}")
                    lines.append(f"    Kaynak: {h['source']}")
        except Exception:
            pass

    # Genel degerlendirme
    lines.append("")
    lines.append("=" * 40)
    lines.append("GENEL DEGERLENDIRME:")

    if total_factors == 0:
        lines.append("  Yetersiz veri")
    else:
        risk_pct = risk_factors / total_factors * 100
        if risk_pct >= 75:
            lines.append(f"  YUKSEK ONCELIK: {risk_factors}/{total_factors} "
                        f"katmanda risk sinyali")
        elif risk_pct >= 50:
            lines.append(f"  ORTA ONCELIK: {risk_factors}/{total_factors} "
                        f"katmanda risk sinyali")
        elif risk_pct >= 25:
            lines.append(f"  DIKKAT: {risk_factors}/{total_factors} "
                        f"katmanda risk sinyali")
        else:
            lines.append(f"  DUSUK: {risk_factors}/{total_factors} "
                        f"katmanda risk sinyali")

    lines.append("")
    lines.append("NOT: Bu bir deprem tahmini degildir.")

    return {
        "text": "\n".join(lines),
        "risk_factors": risk_factors,
        "total_factors": total_factors,
        "risk_ratio": round(risk_factors / max(total_factors, 1), 2),
    }

# =========================================================
# NLP TARAMA
# =========================================================

try:
    from nlp_scanner import get_nlp_info_for_app
    HAS_NLP = True
except Exception:
    HAS_NLP = False


@app.route("/api/nlp")
def api_nlp():
    try:
        lat = float(request.args.get("lat", 0))
        lon = float(request.args.get("lon", 0))
        if lat == 0 and lon == 0:
            return jsonify({"error": "lat ve lon gerekli"}), 400
        if not HAS_NLP:
            return jsonify({"error": "NLP modulu yuklu degil"}), 500
        info = get_nlp_info_for_app(lat, lon)
        return jsonify(clean_nans(info))
    except Exception as e:
        return jsonify({"error": str(e)}), 500
    
# =========================================================
# HARITA
# =========================================================

@app.route("/map")
def serve_map():
    map_path = Path("output/seismo_map.html")
    if not map_path.exists():
        # Haritayi olustur
        try:
            import subprocess
            subprocess.run([sys.executable, "scripts/build_map.py"],
                          capture_output=True)
        except Exception:
            pass

    if map_path.exists():
        return map_path.read_text(encoding="utf-8")
    return "Harita olusturulamadi. Once auto_monitor.py --once calistirin.", 404


@app.route("/api/build_map", methods=["POST"])
def api_build_map():
    try:
        import subprocess
        result = subprocess.run(
            [sys.executable, "scripts/build_map.py"],
            capture_output=True, text=True
        )
        if result.returncode == 0:
            return jsonify({"success": True, "output": result.stdout})
        return jsonify({"error": result.stderr}), 500
    except Exception as e:
        return jsonify({"error": str(e)}), 500
    
@app.route("/api/monitor_data")
def api_monitor_data():
    """Harita icin monitor verisi."""
    try:
        db_path = Path("output/monitor.db")
        if not db_path.exists():
            return jsonify([])
        import sqlite3
        conn = sqlite3.connect(str(db_path))
        rows = conn.execute("""
            SELECT zone_key, zone_name, lat, lon,
                   risk_score, risk_level, pattern_type,
                   n_events, b_value, quiescence, cff_total, gps_vh,
                   source, timestamp
            FROM scan_results
            WHERE id IN (SELECT MAX(id) FROM scan_results GROUP BY zone_key)
            ORDER BY risk_score DESC
        """).fetchall()
        conn.close()
        return jsonify([{
            "key":r[0],"name":r[1],"lat":r[2],"lon":r[3],
            "score":r[4],"level":r[5],"pattern":r[6],
            "n_events":r[7],"b_value":r[8],"quiescence":r[9],
            "cff":r[10],"gps_vh":r[11],"source":r[12],"timestamp":r[13]
        } for r in rows])
    except Exception as e:
        return jsonify([])


@app.route("/api/scored_events")
def api_scored_events():
    """Harita icin tarihsel skorlu olaylar."""
    try:
        path = Path("output/real_risk_scored.csv")
        if not path.exists():
            return jsonify([])
        df = pd.read_csv(path, low_memory=False)
        if "risk_score" not in df.columns:
            return jsonify([])
        lat_col = next((c for c in ["lat","main_lat"] if c in df.columns), None)
        lon_col = next((c for c in ["lon","main_lon"] if c in df.columns), None)
        mw_col = next((c for c in ["mw","main_mw"] if c in df.columns), None)
        dt_col = next((c for c in ["datetime_utc","main_datetime_utc"] if c in df.columns), None)
        if not lat_col or not lon_col:
            return jsonify([])
        result = []
        for _, row in df.nlargest(200, "risk_score").iterrows():
            lat = row.get(lat_col)
            lon = row.get(lon_col)
            if pd.isna(lat) or pd.isna(lon): continue
            result.append({
                "lat":float(lat),"lon":float(lon),
                "score":float(row.get("risk_score",0)),
                "mw":float(row.get(mw_col,0)) if mw_col else 0,
                "date":str(row.get(dt_col,""))[:10] if dt_col else "",
            })
        return jsonify(result)
    except Exception:
        return jsonify([])
    
# =========================================================
# UYARI SISTEMI
# =========================================================

try:
    from alert_system import get_alerts_for_app, check_alerts as run_alert_check
    HAS_ALERTS = True
except Exception:
    HAS_ALERTS = False


@app.route("/api/alerts")
def api_alerts():
    try:
        if not HAS_ALERTS:
            return jsonify({"error": "Uyari modulu yuklu degil"}), 500
        return jsonify(clean_nans(get_alerts_for_app()))
    except Exception as e:
        return jsonify({"error": str(e)}), 500


@app.route("/api/alerts/check", methods=["POST"])
def api_alerts_check():
    try:
        if not HAS_ALERTS:
            return jsonify({"error": "Uyari modulu yuklu degil"}), 500
        alerts = run_alert_check()
        return jsonify(clean_nans({
            "n_alerts": len(alerts),
            "alerts": alerts
        }))
    except Exception as e:
        return jsonify({"error": str(e)}), 500
    
# =========================================================
# PDF RAPOR
# =========================================================

try:
    from pdf_report import generate_pdf, generate_pdf_for_app, get_pdf_cache_path
    from pdf_compare import generate_compare_pdf, get_compare_cache_path
    HAS_PDF = True
except Exception:
    HAS_PDF = False


_PDF_JOBS = {}
_PDF_JOBS_LOCK = threading.Lock()

_DUAL_RISK_CACHE = {}
_DUAL_RISK_CACHE_TTL = 3600  # 1 saat

def _dual_risk_cache_key(lat, lon, ref):
    return f"{lat:.4f}:{lon:.4f}:{ref or 'current'}"

def _get_cached_dual_risk(lat, lon, ref):
    key = _dual_risk_cache_key(lat, lon, ref)
    item = _DUAL_RISK_CACHE.get(key)
    if not item:
        return None
    if (_time.time() - item.get("ts", 0)) > _DUAL_RISK_CACHE_TTL:
        _DUAL_RISK_CACHE.pop(key, None)
        return None
    return dict(item.get("data", {}))

def _set_cached_dual_risk(lat, lon, ref, data):
    key = _dual_risk_cache_key(lat, lon, ref)
    _DUAL_RISK_CACHE[key] = {
        "ts": _time.time(),
        "data": dict(data),
    }

_PDF_DATA_CACHE = {}
_PDF_DATA_CACHE_TTL = 3600  # 1 saat

def _pdf_data_cache_key(lat, lon, ref):
    return f"{lat:.4f}:{lon:.4f}:{ref or 'current'}"

def _get_cached_pdf_data(lat, lon, ref):
    key = _pdf_data_cache_key(lat, lon, ref)
    with _PDF_JOBS_LOCK:
        item = _PDF_DATA_CACHE.get(key)
        if not item:
            return None
        if (_time.time() - item.get("ts", 0)) > _PDF_DATA_CACHE_TTL:
            _PDF_DATA_CACHE.pop(key, None)
            return None
        return dict(item.get("data", {}))

def _set_cached_pdf_data(lat, lon, ref, data):
    key = _pdf_data_cache_key(lat, lon, ref)
    with _PDF_JOBS_LOCK:
        _PDF_DATA_CACHE[key] = {
            "ts": _time.time(),
            "data": dict(data),
        }

def _compute_pdf_risk_summary(row):
    result = predict_risk(row, MODELS, FL)
    if "error" in result:
        return None
    return {
        "score": result["risk_score"],
        "level": result["risk_level"],
        "pattern": result["pattern_type"],
        "components": result["component_scores"],
        "score_semantics": result["score_semantics"],
    }

def _seed_pdf_data_from_uncertainty(lat, lon, ref, feats, meta, uncertainty):
    data = _get_cached_pdf_data(lat, lon, ref) or {
        "lat": lat,
        "lon": lon,
        "ref_date": ref,
        "timestamp": datetime.utcnow().isoformat(),
    }

    data["lat"] = lat
    data["lon"] = lon
    data["ref_date"] = ref
    data["timestamp"] = data.get("timestamp") or datetime.utcnow().isoformat()
    data["seismic_features"] = dict(feats or {})
    data["seismic_meta"] = dict(meta or {})

    if isinstance(uncertainty, dict) and "error" not in uncertainty:
        data["uncertainty"] = dict(uncertainty)

    risk = _compute_pdf_risk_summary(data.get("seismic_features", {}))
    if risk:
        data["risk"] = risk

    _set_cached_pdf_data(lat, lon, ref, data)

def _build_pdf_data_bundle(lat, lon, ref):
    data = _get_cached_pdf_data(lat, lon, ref) or {
        "lat": lat,
        "lon": lon,
        "ref_date": ref,
        "timestamp": datetime.utcnow().isoformat(),
    }

    data["lat"] = lat
    data["lon"] = lon
    data["ref_date"] = ref
    data["timestamp"] = data.get("timestamp") or datetime.utcnow().isoformat()

    if "seismic_features" not in data or "seismic_meta" not in data:
        feats, meta = fetch_best(lat, lon, 300, 2.5, ref_date=ref)
        if feats is None:
            raise ValueError("PDF icin sismik veri alinamadi")
        data["seismic_features"] = dict(feats)
        data["seismic_meta"] = dict(meta or {})

    if "risk" not in data:
        risk = _compute_pdf_risk_summary(data.get("seismic_features", {}))
        if risk:
            data["risk"] = risk

    if "zone" not in data:
        try:
            zones_path = Path("data/zones_extended.json")
            if zones_path.exists():
                zones_raw = json.loads(zones_path.read_text(encoding="utf-8"))
                if isinstance(zones_raw, dict):
                    zone_iter = list(zones_raw.values())
                elif isinstance(zones_raw, list):
                    zone_iter = zones_raw
                else:
                    zone_iter = []

                best_zone = None
                best_dist = None

                for z in zone_iter:
                    if not isinstance(z, dict):
                        continue
                    zlat = z.get("lat")
                    zlon = z.get("lon")
                    if zlat is None or zlon is None:
                        continue
                    try:
                        d = ((float(zlat) - lat) ** 2 + (float(zlon) - lon) ** 2) ** 0.5
                    except Exception:
                        continue
                    if best_dist is None or d < best_dist:
                        best_dist = d
                        best_zone = z

                if best_zone and best_dist is not None and best_dist < 5.0:
                    data["zone"] = dict(best_zone)
        except Exception:
            pass

    if "faults" not in data:
        try:
            from fault_distance import get_fault_info_for_app
            data["faults"] = get_fault_info_for_app(lat, lon)
        except Exception:
            pass

    if "cff" not in data:
        try:
            from coulomb_simple import compute_cff_for_app
            data["cff"] = compute_cff_for_app(lat, lon, ref)
        except Exception:
            pass

    if "gps" not in data:
        try:
            from gps_velocity import get_gps_info_for_app
            data["gps"] = get_gps_info_for_app(lat, lon)
        except Exception:
            pass

    if "nlp" not in data:
        try:
            from nlp_scanner import get_nlp_info_for_app
            data["nlp"] = get_nlp_info_for_app(lat, lon)
        except Exception:
            pass


    if "dual_risk" not in data:
        try:
            cached_dr = _get_cached_dual_risk(lat, lon, ref)
            if cached_dr is not None:
                data["dual_risk"] = cached_dr
            elif HAS_DUAL_RISK:
                dr_result = dr_analyze_zone(lat=lat, lon=lon, ref_date=ref)
                if isinstance(dr_result, dict):
                    data["dual_risk"] = dr_result
                    try:
                        _set_cached_dual_risk(lat, lon, ref, dr_result)
                    except Exception:
                        pass
        except Exception:
            pass
    _set_cached_pdf_data(lat, lon, ref, data)
    return data

def _prewarm_pdf_bundle_async(lat, lon, ref):
    """Uncertainty sonrasi PDF icin gerekli tum verileri arka planda hazirla."""
    key = _pdf_data_cache_key(lat, lon, ref)

    with _PDF_JOBS_LOCK:
        existing = _PDF_JOBS.get(f"prewarm:{key}")
        if existing and existing.get("status") == "running":
            return
        _PDF_JOBS[f"prewarm:{key}"] = {
            "status": "running",
            "started_at": _time.time(),
        }

    def worker():
        try:
            _build_pdf_data_bundle(lat, lon, ref)
            with _PDF_JOBS_LOCK:
                _PDF_JOBS[f"prewarm:{key}"] = {
                    "status": "ready",
                    "started_at": _PDF_JOBS.get(f"prewarm:{key}", {}).get("started_at", _time.time()),
                    "updated_at": _time.time(),
                }
        except Exception as e:
            with _PDF_JOBS_LOCK:
                _PDF_JOBS[f"prewarm:{key}"] = {
                    "status": "error",
                    "error": str(e),
                    "updated_at": _time.time(),
                }

    threading.Thread(
        target=worker,
        daemon=True,
        name=f"prewarm-{key.replace(':', '_')}",
    ).start()


def _generate_pdf_from_bundle(lat, lon, ref):
    cache_path = Path(str(get_pdf_cache_path(lat, lon, ref)))
    cache_path.parent.mkdir(parents=True, exist_ok=True)

    if cache_path.exists():
        age = _time.time() - cache_path.stat().st_mtime
        if age < _PDF_DATA_CACHE_TTL:
            return str(cache_path)

    data = _build_pdf_data_bundle(lat, lon, ref)
    out = generate_pdf(data, str(cache_path))
    return str(out)



def _pdf_job_key(lat, lon, ref):
    return f"{lat:.4f}:{lon:.4f}:{ref or 'current'}"


def _pdf_url(base, lat, lon, ref):
    url = f"{base}?lat={lat}&lon={lon}"
    if ref:
        url += f"&ref_date={ref}"
    return url


def _start_pdf_job(lat, lon, ref):
    key = _pdf_job_key(lat, lon, ref)
    with _PDF_JOBS_LOCK:
        job = _PDF_JOBS.get(key, {})
        if job.get("status") == "running":
            return key, False
        _PDF_JOBS[key] = {
            "status": "running",
            "started_at": _time.time(),
            "updated_at": _time.time(),
        }

    def worker():
        try:
            path = _generate_pdf_from_bundle(lat, lon, ref)
            with _PDF_JOBS_LOCK:
                _PDF_JOBS[key] = {
                    "status": "ready",
                    "path": str(path),
                    "started_at": _PDF_JOBS.get(key, {}).get("started_at", _time.time()),
                    "updated_at": _time.time(),
                }
        except Exception as e:
            with _PDF_JOBS_LOCK:
                _PDF_JOBS[key] = {
                    "status": "error",
                    "error": str(e),
                    "started_at": _PDF_JOBS.get(key, {}).get("started_at", _time.time()),
                    "updated_at": _time.time(),
                }

    threading.Thread(
        target=worker,
        daemon=True,
        name=f"pdf-{key.replace(':', '_')}",
    ).start()
    return key, True


@app.route("/api/pdf/start")
def api_pdf_start():
    try:
        lat = float(request.args.get("lat", 0))
        lon = float(request.args.get("lon", 0))
        ref = request.args.get("ref_date")
        if lat == 0 and lon == 0:
            return jsonify({"error": "lat ve lon gerekli"}), 400
        if not HAS_PDF:
            return jsonify({"error": "PDF modulu yuklu degil"}), 500

        cache_path = Path(str(get_pdf_cache_path(lat, lon, ref)))
        if cache_path.exists():
            return jsonify({
                "status": "ready",
                "download_url": _pdf_url("/api/pdf", lat, lon, ref),
                "status_url":   _pdf_url("/api/pdf/status", lat, lon, ref),
            }), 200

        key, started = _start_pdf_job(lat, lon, ref)
        return jsonify({
            "status": "running",
            "started": started,
            "download_url": _pdf_url("/api/pdf", lat, lon, ref),
            "status_url":   _pdf_url("/api/pdf/status", lat, lon, ref),
        }), 202
    except Exception as e:
        return jsonify({"error": str(e)}), 500


@app.route("/api/pdf/status")
def api_pdf_status():
    try:
        lat = float(request.args.get("lat", 0))
        lon = float(request.args.get("lon", 0))
        ref = request.args.get("ref_date")
        if lat == 0 and lon == 0:
            return jsonify({"error": "lat ve lon gerekli"}), 400
        if not HAS_PDF:
            return jsonify({"error": "PDF modulu yuklu degil"}), 500

        cache_path = Path(str(get_pdf_cache_path(lat, lon, ref)))
        if cache_path.exists():
            return jsonify({
                "status": "ready",
                "download_url": _pdf_url("/api/pdf", lat, lon, ref),
                "status_url":   _pdf_url("/api/pdf/status", lat, lon, ref),
            }), 200

        key = _pdf_job_key(lat, lon, ref)
        with _PDF_JOBS_LOCK:
            job = dict(_PDF_JOBS.get(key, {}))

        if not job:
            return jsonify({
                "status": "not_started",
                "start_url":    _pdf_url("/api/pdf/start", lat, lon, ref),
                "download_url": _pdf_url("/api/pdf", lat, lon, ref),
                "status_url":   _pdf_url("/api/pdf/status", lat, lon, ref),
            }), 200

        payload = {
            "status":       job.get("status", "unknown"),
            "download_url": _pdf_url("/api/pdf", lat, lon, ref),
            "status_url":   _pdf_url("/api/pdf/status", lat, lon, ref),
        }
        if job.get("error"):
            payload["error"] = job["error"]
        code = 200 if job.get("status") == "ready" else 202
        return jsonify(payload), code
    except Exception as e:
        return jsonify({"error": str(e)}), 500


@app.route("/api/pdf")
def api_pdf():
    try:
        lat = float(request.args.get("lat", 0))
        lon = float(request.args.get("lon", 0))
        ref = request.args.get("ref_date")
        auto_start = str(request.args.get("async", "0")).lower() in ("1", "true")
        if lat == 0 and lon == 0:
            return jsonify({"error": "lat ve lon gerekli"}), 400
        if not HAS_PDF:
            return jsonify({"error": "PDF modulu yuklu degil"}), 500

        cache_path = Path(str(get_pdf_cache_path(lat, lon, ref)))
        if cache_path.exists():
            return send_from_directory(
                str(cache_path.parent),
                cache_path.name,
                as_attachment=True,
            )

        if auto_start:
            key, started = _start_pdf_job(lat, lon, ref)
            return jsonify({
                "status": "running",
                "started": started,
                "message": "PDF hazirlaniyor",
                "status_url":   _pdf_url("/api/pdf/status", lat, lon, ref),
                "download_url": _pdf_url("/api/pdf", lat, lon, ref),
            }), 202

        return jsonify({
            "status": "not_ready",
            "message": "PDF hazir degil. /api/pdf/start veya /api/pdf?async=1 kullanin.",
            "start_url":    _pdf_url("/api/pdf/start", lat, lon, ref),
            "status_url":   _pdf_url("/api/pdf/status", lat, lon, ref),
            "download_url": _pdf_url("/api/pdf", lat, lon, ref),
        }), 202
    except Exception as e:
        return jsonify({"error": str(e)}), 500
    
# =========================================================
# API DOKUMANTASYONU / SWAGGER
# =========================================================

def build_openapi_spec():
    return {
        "openapi": "3.0.3",
        "info": {
            "title": "SeismoPattern API",
            "version": "4.5.0",
            "description": (
                "Deprem oncu sablon analiz sistemi API'si. "
                "ISC+USGS sismik veri, fay bilgisi, Coulomb stres, GPS deformasyon "
                "ve NLP tarihsel kayitlarini birlestirir."
            ),
        },
        "servers": [
            {"url": "http://127.0.0.1:5000", "description": "Local Flask server"}
        ],
        "paths": {
            "/api/status": {
                "get": {
                    "summary": "Sistem durumu",
                    "responses": {
                        "200": {"description": "API durumu"}
                    }
                }
            },
            "/api/predict": {
                "post": {
                    "summary": "Manuel risk tahmini",
                    "requestBody": {
                        "required": True,
                        "content": {
                            "application/json": {
                                "schema": {
                                    "type": "object",
                                    "properties": {
                                        "count_0_1y": {"type": "number"},
                                        "count_1_2y": {"type": "number"},
                                        "count_2_3y": {"type": "number"},
                                        "accel_90d": {"type": "number"},
                                        "w1_b_value": {"type": "number"},
                                        "w3_b_value": {"type": "number"},
                                        "w1_max_mw": {"type": "number"},
                                        "w1_mean_mw": {"type": "number"},
                                        "w1_mean_dist_km": {"type": "number"},
                                        "w3_mean_dist_km": {"type": "number"},
                                        "w1_mean_depth_km": {"type": "number"},
                                        "w3_mean_depth_km": {"type": "number"},
                                    }
                                },
                                "example": {
                                    "count_0_1y": 45,
                                    "count_1_2y": 20,
                                    "count_2_3y": 15,
                                    "accel_90d": 4.2,
                                    "w1_b_value": 0.72,
                                    "w3_b_value": 0.91,
                                    "w1_max_mw": 6.8,
                                    "w1_mean_mw": 5.8,
                                    "w1_mean_dist_km": 95,
                                    "w3_mean_dist_km": 140,
                                    "w1_mean_depth_km": 25,
                                    "w3_mean_depth_km": 32
                                }
                            }
                        }
                    },
                    "responses": {
                        "200": {"description": "Risk tahmin sonucu"}
                    }
                }
            },
            "/api/realtime": {
                "post": {
                    "summary": "Canli ISC+USGS analiz",
                    "requestBody": {
                        "required": True,
                        "content": {
                            "application/json": {
                                "example": {
                                    "lat": 40.77,
                                    "lon": 29.00,
                                    "radius_km": 300,
                                    "min_mag": 2.5
                                }
                            }
                        }
                    },
                    "responses": {
                        "200": {"description": "Canli analiz sonucu"}
                    }
                }
            },
            "/api/omori": {
                "get": {
                    "summary": "Omori-Utsu artci sonimleme analizi",
                    "parameters": [
                        {
                            "name": "lat",
                            "in": "query",
                            "required": True,
                            "schema": {"type": "number"},
                            "description": "Analiz merkezi enlem"
                        },
                        {
                            "name": "lon",
                            "in": "query",
                            "required": True,
                            "schema": {"type": "number"},
                            "description": "Analiz merkezi boylam"
                        },
                        {
                            "name": "ref_date",
                            "in": "query",
                            "required": True,
                            "schema": {"type": "string"},
                            "description": "Ana sok tarihi/zamani (orn. 1999-08-17 veya 1999-08-17T00:00:00Z)"
                        },
                        {
                            "name": "radius_km",
                            "in": "query",
                            "required": False,
                            "schema": {"type": "integer", "default": 150},
                            "description": "Sorgu yaricapi (km)"
                        },
                        {
                            "name": "days",
                            "in": "query",
                            "required": False,
                            "schema": {"type": "integer", "default": 30},
                            "description": "Ana sok sonrasi fit penceresi (gun)"
                        },
                        {
                            "name": "min_mag",
                            "in": "query",
                            "required": False,
                            "schema": {"type": "number", "default": 3.0},
                            "description": "Minimum magnitud filtresi"
                        }
                    ],
                    "responses": {
                        "200": {
                            "description": "Omori-Utsu fit sonucu",
                            "content": {
                                "application/json": {
                                    "example": {
                                        "ok": True,
                                        "lat": 40.76,
                                        "lon": 29.97,
                                        "radius_km": 150,
                                        "main_event_time": "1999-08-17T00:00:00+00:00",
                                        "window_days": 30.0,
                                        "min_mag": 3.0,
                                        "n_events": 597,
                                        "catalog_events_total": 787,
                                        "fit": {
                                            "K": 125.38982,
                                            "c": 0.562768,
                                            "p": 0.882104,
                                            "log_likelihood": 1457.3759,
                                            "aic": -2908.7519,
                                            "bic": -2895.5761
                                        },
                                        "expected": {
                                            "next_1d": 6.08,
                                            "next_7d": 39.31,
                                            "next_30d": 134.03
                                        },
                                        "p_deviation": {
                                            "historical_mean": 1.1,
                                            "historical_std": 0.2,
                                            "z_score": -1.0895,
                                            "status": "normal",
                                            "interpretation": "p-degeri tipik aralikta."
                                        },
                                        "diagnostics": {
                                            "t_min_days": 0.001165,
                                            "t_max_days": 29.864277,
                                            "optimizer_success": True,
                                            "optimizer_message": "CONVERGENCE"
                                        },
                                        "cache": False,
                                        "elapsed_sec": 0.1
                                    }
                                }
                            }
                        },
                        "400": {"description": "Eksik veya gecersiz parametre"},
                        "500": {"description": "Sunucu/modul hatasi"}
                    }
                }
            },            "/api/historical": {
                "post": {
                    "summary": "Tarihsel analiz",
                    "requestBody": {
                        "required": True,
                        "content": {
                            "application/json": {
                                "example": {
                                    "lat": 38.30,
                                    "lon": 142.37,
                                    "radius_km": 300,
                                    "min_mag": 2.5,
                                    "ref_date": "2011-02-11"
                                }
                            }
                        }
                    },
                    "responses": {
                        "200": {"description": "Tarihsel analiz sonucu"}
                    }
                }
            },
            "/api/geodynamic": {
                "get": {
                    "summary": "Birlesik jeodinamik ozet",
                    "parameters": [
                        {"name": "lat", "in": "query", "required": True, "schema": {"type": "number"}},
                        {"name": "lon", "in": "query", "required": True, "schema": {"type": "number"}},
                        {"name": "ref_date", "in": "query", "required": False, "schema": {"type": "string"}}
                    ],
                    "responses": {
                        "200": {"description": "Sismik + Fay + CFF + GPS + NLP birlesik ozet"}
                    }
                }
            },
            "/api/faults": {
                "get": {
                    "summary": "Fay bilgisi",
                    "parameters": [
                        {"name": "lat", "in": "query", "required": True, "schema": {"type": "number"}},
                        {"name": "lon", "in": "query", "required": True, "schema": {"type": "number"}}
                    ],
                    "responses": {
                        "200": {"description": "En yakin faylar ve fay feature'lari"}
                    }
                }
            },
            "/api/cff": {
                "get": {
                    "summary": "Coulomb stres ozeti",
                    "parameters": [
                        {"name": "lat", "in": "query", "required": True, "schema": {"type": "number"}},
                        {"name": "lon", "in": "query", "required": True, "schema": {"type": "number"}},
                        {"name": "ref_date", "in": "query", "required": False, "schema": {"type": "string"}}
                    ],
                    "responses": {
                        "200": {"description": "Basitlestirilmis CFF sonucu"}
                    }
                }
            },
            "/api/gps": {
                "get": {
                    "summary": "GPS velocity / strain bilgisi",
                    "parameters": [
                        {"name": "lat", "in": "query", "required": True, "schema": {"type": "number"}},
                        {"name": "lon", "in": "query", "required": True, "schema": {"type": "number"}}
                    ],
                    "responses": {
                        "200": {"description": "Yakin GPS istasyonlari ve deformasyon ozeti"}
                    }
                }
            },
            "/api/nlp": {
                "get": {
                    "summary": "Tarihsel NLP precursor kayitlari",
                    "parameters": [
                        {"name": "lat", "in": "query", "required": True, "schema": {"type": "number"}},
                        {"name": "lon", "in": "query", "required": True, "schema": {"type": "number"}}
                    ],
                    "responses": {
                        "200": {"description": "Yakin tarihsel oncu kayitlari"}
                    }
                }
            },
            "/api/zones": {
                "get": {
                    "summary": "Bilinen riskli bolgeler veritabani",
                    "responses": {
                        "200": {"description": "25 bolgelik genisletilmis veritabani"}
                    }
                }
            },
            "/api/alerts": {
                "get": {
                    "summary": "Son uyarilar",
                    "responses": {
                        "200": {"description": "Son 7 ve 30 gun uyarilari"}
                    }
                }
            },
            "/api/alerts/check": {
                "post": {
                    "summary": "Uyari kontrolu calistir",
                    "responses": {
                        "200": {"description": "Uretilen yeni uyarilar"}
                    }
                }
            },
            "/api/monitor_data": {
                "get": {
                    "summary": "Harita icin monitor verisi",
                    "responses": {
                        "200": {"description": "Son tarama skorlarinin listesi"}
                    }
                }
            },
            "/api/scored_events": {
                "get": {
                    "summary": "Harita icin tarihsel skorlu olaylar",
                    "responses": {
                        "200": {"description": "Tarihsel buyuk deprem skor listesi"}
                    }
                }
            },
            "/api/pdf": {
                "get": {
                    "summary": "PDF rapor indir",
                    "parameters": [
                        {"name": "lat", "in": "query", "required": True, "schema": {"type": "number"}},
                        {"name": "lon", "in": "query", "required": True, "schema": {"type": "number"}},
                        {"name": "ref_date", "in": "query", "required": False, "schema": {"type": "string"}}
                    ],
                    "responses": {
                        "200": {"description": "PDF dosyasi"}
                    }
                }
            }
        }
    }


@app.route("/api/openapi.json")
def api_openapi():
    return jsonify(build_openapi_spec())


@app.route("/docs")
def api_docs():
    return """<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <title>SeismoPattern API Docs</title>
  <link rel="stylesheet" href="https://unpkg.com/swagger-ui-dist@5/swagger-ui.css" />
  <style>body{margin:0;}</style>
</head>
<body>
  <div id="swagger-ui"></div>
  <script src="https://unpkg.com/swagger-ui-dist@5/swagger-ui-bundle.js"></script>
  <script>
    window.onload = function() {
      SwaggerUIBundle({
        url: "/api/openapi.json",
        dom_id: "#swagger-ui",
        deepLinking: true,
        presets: [SwaggerUIBundle.presets.apis],
        layout: "BaseLayout"
      });
    };
  </script>
</body>
</html>"""

# =========================================================
# UNCERTAINTY API
# =========================================================

# UNCERTAINTY API
# =========================================================

@app.route("/api/uncertainty")
def api_uncertainty():
    """
    Gercek bootstrap ensemble ile tahmin belirsizligi hesapla.
    """
    try:
        lat = float(request.args.get("lat", 0))
        lon = float(request.args.get("lon", 0))

        if lat == 0 and lon == 0:
            return jsonify({"error": "lat ve lon gerekli"}), 400

        feats, meta = fetch_best(lat, lon, 300, 2.5)
        if feats is None:
            return jsonify({"error": "Veri alinamadi"}), 400

        # Gercek bootstrap belirsizligi
        try:
            from bootstrap_uncertainty import predict_with_uncertainty
        except Exception as e:
            return jsonify({
                "error": f"bootstrap_uncertainty import hatasi: {e}"
            }), 500

        result = predict_with_uncertainty(feats)

        if "error" in result:
            return jsonify(clean_nans(result)), 500

        # Meta bilgi ekle
        result["lat"] = lat
        result["lon"] = lon
        result["n_events"] = meta.get("n_total")

        raw_source = meta.get("source")
        cache_flag = bool(meta.get("cache", False))

        # Tutarlilik: source="cache" ise cache de True olmali
        if isinstance(raw_source, str) and raw_source.strip().lower() == "cache":
            cache_flag = True

        result["source"] = raw_source
        result["cache"] = cache_flag

        return jsonify(clean_nans(result))

    except Exception as e:
        return jsonify({"error": str(e)}), 500

# =========================================================
# SHAP API
# =========================================================

@app.route("/api/shap")
def api_shap():
    try:
        shap_path = Path("output/shap_analysis/shap_importance.csv")
        if not shap_path.exists():
            return jsonify({"error": "SHAP analizi bulunamadi"}), 404

        df = pd.read_csv(shap_path)

        # İlk 20 feature'ı döndür
        return jsonify(clean_nans(df.head(20).to_dict("records")))
    except Exception as e:
        return jsonify({"error": str(e)}), 500

# =========================================================
# PDF COMPARE API (Zone Compare)
# =========================================================

@app.route("/api/pdf/compare")
def api_pdf_compare():
    """Iki zone icin karsilastirmali PDF rapor uretir ve indirir."""
    try:
        lat_a = float(request.args.get("lat_a", 0))
        lon_a = float(request.args.get("lon_a", 0))
        lat_b = float(request.args.get("lat_b", 0))
        lon_b = float(request.args.get("lon_b", 0))
        ref = request.args.get("ref_date")

        if lat_a == 0 and lon_a == 0:
            return jsonify({"error": "lat_a ve lon_a gerekli"}), 400
        if lat_b == 0 and lon_b == 0:
            return jsonify({"error": "lat_b ve lon_b gerekli"}), 400
        if not HAS_PDF:
            return jsonify({"error": "PDF modulu yuklu degil"}), 500

        cache_path = get_compare_cache_path(lat_a, lon_a, lat_b, lon_b)

        # Cache kontrolu (1 saat TTL)
        if cache_path.exists():
            age = _time.time() - cache_path.stat().st_mtime
            if age < _PDF_DATA_CACHE_TTL:
                return send_file(str(cache_path), as_attachment=True,
                    download_name=cache_path.name, mimetype="application/pdf")

        # Iki zone icin veri paketi hazirla
        data_a = _build_pdf_data_bundle(lat_a, lon_a, ref)
        data_b = _build_pdf_data_bundle(lat_b, lon_b, ref)

        # dual_risk field'ini datalara ekle (compare rendering onu bekliyor)
        # _build_pdf_data_bundle zaten dual_risk'i icerir (v6.0'da eklendi)

        generate_compare_pdf(data_a, data_b, str(cache_path))

        return send_file(str(cache_path), as_attachment=True,
            download_name=cache_path.name, mimetype="application/pdf")

    except Exception as e:
        return jsonify({"error": str(e), "type": type(e).__name__}), 500


# =========================================================
# DUAL RISK API
# =========================================================

try:
    from dual_risk_framework import analyze_zone as dr_analyze_zone
    HAS_DUAL_RISK = True
except Exception:
    HAS_DUAL_RISK = False


@app.route("/api/dual_risk")
def api_dual_risk():
    try:
        lat_str = request.args.get("lat", "0")
        lon_str = request.args.get("lon", "0")
        ref = request.args.get("ref_date")
        try:
            lat_val = float(lat_str)
            lon_val = float(lon_str)
        except (ValueError, TypeError):
            lat_val = 0.0
            lon_val = 0.0

        if lat_val != 0 or lon_val != 0:
            cached = _get_cached_dual_risk(lat_val, lon_val, ref)
            if cached is not None:
                cached["cache_hit"] = True
                return jsonify(clean_nans(cached))

        zone_key = request.args.get("zone")

        if not HAS_DUAL_RISK:
            return jsonify({"error": "Dual risk modulu yuklu degil"}), 500

        if zone_key:
            result = dr_analyze_zone(zone_key=zone_key, ref_date=ref)
        elif lat_val != 0 or lon_val != 0:
            result = dr_analyze_zone(lat=lat_val, lon=lon_val, ref_date=ref)
        else:
            return jsonify({"error": "zone veya lat/lon gerekli"}), 400

        # Sonucu cache'le
        if isinstance(result, dict) and (lat_val != 0 or lon_val != 0):
            try:
                _set_cached_dual_risk(lat_val, lon_val, ref, result)
            except Exception:
                pass

        return jsonify(result)
    except Exception as e:
        return jsonify({"error": str(e)}), 500


@app.route("/api/dual_risk_table")
def api_dual_risk_table():
    """Tüm bölgeler için dual risk tablosu."""
    try:
        csv_path = Path("output/dual_risk/dual_risk_table.csv")
        if not csv_path.exists():
            return jsonify({"error": "Tablo bulunamadi. --all calistirin."}), 404
        df = pd.read_csv(csv_path, low_memory=False)
        df = df.sort_values("combined_score", ascending=False)
        return jsonify(clean_nans(df.head(25).to_dict("records")))
    except Exception as e:
        return jsonify({"error": str(e)}), 500

# =========================================================
# DEBIASED MODEL API
# =========================================================

_DEBIASED_MODEL = None
_DEBIASED_FEATS = None
_DEBIASED_ERROR = None

deb_path = Path("output/counterfactual/debiased_model.joblib")
deb_feat_path = Path("output/counterfactual/debiased_features.json")

if not deb_path.exists():
    _DEBIASED_ERROR = f"Model dosyasi yok: {deb_path}"
    print(f"  {_DEBIASED_ERROR}")
elif not deb_feat_path.exists():
    _DEBIASED_ERROR = f"Feature dosyasi yok: {deb_feat_path}"
    print(f"  {_DEBIASED_ERROR}")
else:
    try:
        _DEBIASED_MODEL = joblib.load(deb_path)
        with open(deb_feat_path) as f:
            _DEBIASED_FEATS = json.load(f)
        print(f"  Debiased model yuklendi: {len(_DEBIASED_FEATS)} feature")
    except Exception as e:
        _DEBIASED_ERROR = f"joblib.load hatasi: {type(e).__name__}: {e}"
        print(f"  Debiased model yuklenemedi: {_DEBIASED_ERROR}")


@app.route("/api/debiased_predict")
def api_debiased():
    """Magnitude-free tahmin (bolge imzasi azaltilmis)."""
    try:
        lat = float(request.args.get("lat", 0))
        lon = float(request.args.get("lon", 0))
        if lat == 0 and lon == 0:
            return jsonify({"error": "lat ve lon gerekli"}), 400
        if _DEBIASED_MODEL is None:
            return jsonify({"error": "Debiased model yuklu degil", "detail": _DEBIASED_ERROR}), 500

        feats, meta = fetch_best(lat, lon, 300, 2.5)
        if feats is None:
            return jsonify({"error": meta}), 400

        row = add_derived(feats)
        x = pd.DataFrame([{f: row.get(f, np.nan) for f in _DEBIASED_FEATS}])
        score = float(_DEBIASED_MODEL.predict_proba(x)[0, 1])

        return jsonify(clean_nans({
            "debiased_score": round(score, 4),
            "debiased_level": risk_level(score),
            "note": "Magnitude feature'lar cikarilmis, bolge imzasi azaltilmis model",
            "meta": meta,
        }))
    except Exception as e:
        return jsonify({"error": str(e)}), 500

# =========================================================
# QUALITY ADJUSTED RISK API
# =========================================================

try:
    from quality_adjusted_risk import get_adjusted_risk_for_app
    HAS_QAR = True
    print("  Quality-adjusted risk modulu yuklendi")
except Exception:
    HAS_QAR = False


@app.route("/api/quality_risk")
def api_quality_risk():
    try:
        lat = float(request.args.get("lat", 0))
        lon = float(request.args.get("lon", 0))
        ref = request.args.get("ref_date")
        lt = request.args.get("lt_score")
        lt = float(lt) if lt else None

        if lat == 0 and lon == 0:
            return jsonify({"error": "lat ve lon gerekli"}), 400
        if not HAS_QAR:
            return jsonify({"error": "Quality risk modulu yuklu degil"}), 500

        result = get_adjusted_risk_for_app(lat, lon, ref, lt)
        # Model/veri yoksa analiz gecersizdir; 200 ile 'dusuk risk' donme.
        if isinstance(result, dict) and result.get("valid") is False:
            return jsonify(clean_nans(result)), 503
        return jsonify(clean_nans(result))
    except ValueError as e:
        return jsonify({"error": f"Gecersiz parametre: {e}"}), 400
    except Exception as e:
        app.logger.exception("quality_risk hatasi")
        return jsonify({"error": "quality_risk hesaplanamadi",
                        "type": type(e).__name__}), 500

# =========================================================
# SURVIVAL HAZARD API
# =========================================================

try:
    from survival_hazard_model import analyze_hazard
    HAS_HAZARD_API = True
    print("  Survival hazard modulu yuklendi")
except Exception:
    HAS_HAZARD_API = False


@app.route("/api/hazard")
def api_hazard():
    try:
        zone_key = request.args.get("zone")
        lat = request.args.get("lat")
        lon = request.args.get("lon")
        ref = request.args.get("ref_date")

        if not HAS_HAZARD_API:
            return jsonify({"error": "Hazard modulu yuklu degil"}), 500

        if zone_key:
            result = analyze_hazard(zone_key=zone_key, ref_date=ref)
        elif lat and lon:
            result = analyze_hazard(lat=float(lat), lon=float(lon), ref_date=ref)
        else:
            return jsonify({"error": "zone veya lat/lon gerekli"}), 400

        # Sadece ozet dondur (tam JSON cok buyuk)
        hz = result.get("hazards", {})
        lt = result.get("long_term", {})
        st = result.get("short_term", {})
        z = result.get("zone", {})

        return jsonify(clean_nans({
            "zone": z.get("name"),
            "long_term": {
                "score": lt.get("score"),
                "level": lt.get("level"),
                "factors": lt.get("factors", [])[:4],
            },
            "short_term": {
                "st_raw": st.get("st_raw"),
                "st_debiased": st.get("st_debiased"),
                "st_adjusted": st.get("st_adjusted"),
                "st_adjusted_level": st.get("st_adjusted_level"),
                "confidence": st.get("confidence"),
                "tectonic_class": st.get("tectonic_class"),
            },
            "hazards": {
                "30d": hz.get("30d"),
                "90d": hz.get("90d"),
                "1y": hz.get("1y"),
                "5y": hz.get("5y"),
                "total_multiplier": hz.get("total_multiplier"),
            },
        }))
    except Exception as e:
        return jsonify({"error": str(e)}), 500


@app.route("/api/hazard_table")
def api_hazard_table():
    """Tum bolgeler icin hazard tablosu (CSV'den)."""
    try:
        csv_path = Path("output/survival_hazard/hazard_table.csv")
        if not csv_path.exists():
            return jsonify({"error": "Tablo yok. --all calistirin."}), 404
        df = pd.read_csv(csv_path)
        df = df.sort_values("1y", ascending=False)
        return jsonify(clean_nans(df.head(25).to_dict("records")))
    except Exception as e:
        return jsonify({"error": str(e)}), 500
    
# =========================================================
# MAIN
# =========================================================


# =========================================================
# OMORI-UTSU ARTCI SONIMLEME
# =========================================================

_OMORI_CACHE = {}
_OMORI_CACHE_TTL = 6 * 3600  # 6 saat


@app.route("/api/omori")
def api_omori():
    """
    Omori-Utsu artci sonimleme analizi.
    MLE ile p, K, c parametreleri tahmin eder.

    Query params:
        lat       (float, zorunlu)
        lon       (float, zorunlu)
        ref_date  (str, zorunlu, ISO format: 2024-01-01 veya 2024-01-01T00:00:00Z)
        radius_km (int, default 150)
        days      (int, default 30)
        min_mag   (float, default 3.0)
    """
    import time as _t
    t0 = _t.time()

    try:
        lat = request.args.get("lat")
        lon = request.args.get("lon")
        ref_date = request.args.get("ref_date")

        if not lat or not lon or not ref_date:
            return jsonify({"error": "lat, lon ve ref_date zorunlu", "usage": "/api/omori?lat=40.76&lon=29.97&ref_date=1999-08-17"}), 400

        lat = float(lat)
        lon = float(lon)
        radius_km = int(request.args.get("radius_km", 150))
        days = int(request.args.get("days", 30))
        min_mag = float(request.args.get("min_mag", 3.0))

        # Cache kontrol
        cache_key = f"{lat:.3f}|{lon:.3f}|{ref_date}|{radius_km}|{days}|{min_mag}"
        now_ts = _t.time()
        if cache_key in _OMORI_CACHE:
            ts, cached_result = _OMORI_CACHE[cache_key]
            if (now_ts - ts) < _OMORI_CACHE_TTL:
                cached_result["cache"] = True
                cached_result["cache_age_sec"] = int(now_ts - ts)
                cached_result["elapsed_sec"] = 0.0
                return jsonify(clean_nans(cached_result))

        # Omori modulu kontrol
        if not HAS_OMORI:
            return jsonify({"error": "Omori modulu yuklu degil"}), 500

        # ref_date parse
        from datetime import datetime as _dt, timezone as _tz
        ref_clean = ref_date.replace("Z", "+00:00")
        try:
            if "T" in ref_clean:
                main_event_time = _dt.fromisoformat(ref_clean)
            else:
                main_event_time = _dt.strptime(ref_clean.split("+")[0], "%Y-%m-%d")
        except Exception as parse_err:
            return jsonify({"error": f"ref_date parse hatasi: {parse_err}", "ref_date": ref_date}), 400

        if main_event_time.tzinfo is None:
            main_event_time = main_event_time.replace(tzinfo=_tz.utc)

        # ISC+USGS ile artci katalog cek
        # ref_date'ten itibaren 'days' gun sonrasina kadar olan pencereyi alalim
        fetch_end_date = main_event_time + timedelta(days=days)
        fetch_ref = fetch_end_date.strftime("%Y-%m-%d")

        feats, meta = fetch_best(lat, lon, radius_km=radius_km, min_mag=min_mag, ref_date=fetch_ref)

        if feats is None:
            return jsonify({"error": "Sismik veri alinamadi", "lat": lat, "lon": lon}), 500

        # meta'dan ham event listesi cikar
        raw_events = meta.get("events", []) if meta else []

        # Eger meta'da event listesi yoksa, ISC CSV cache'ten oku
        if not raw_events:
            try:
                import pandas as _pd
                synthetic_id = (
                    f"live_{lat:.3f}_{lon:.3f}_{radius_km}_{min_mag}_{fetch_ref}"
                    .replace("-", "m").replace(".", "p")
                )
                cache_csv = Path("output") / "isc_regional" / f"{synthetic_id}_v2.csv"
                if cache_csv.exists():
                    df_cache = _pd.read_csv(cache_csv)
                    df_cache["time"] = _pd.to_datetime(df_cache["time"])
                    raw_events = [
                        {"time": row["time"].to_pydatetime(), "mag": row["magnitude"]}
                        for _, row in df_cache.iterrows()
                        if _pd.notna(row.get("magnitude"))
                    ]
            except Exception:
                pass

        if not raw_events:
            return jsonify(clean_nans({
                "ok": False,
                "reason": "no_event_data",
                "detail": "ISC/USGS sorgusu basarili ama ham event listesi alinamadi.",
                "lat": lat, "lon": lon, "ref_date": ref_date,
                "elapsed_sec": round(_t.time() - t0, 2)
            }))

        # Omori fit
        result = omori_fit_func(
            events=raw_events,
            main_event_time=main_event_time,
            min_mag=min_mag,
            fit_window_days=float(days),
        )

        # Meta bilgi ekle
        result["lat"] = lat
        result["lon"] = lon
        result["radius_km"] = radius_km
        result["catalog_events_total"] = len(raw_events)
        result["cache"] = False
        result["elapsed_sec"] = round(_t.time() - t0, 2)

        # Cache'e yaz
        _OMORI_CACHE[cache_key] = (now_ts, result)

        return jsonify(clean_nans(result))

    except Exception as e:
        import traceback
        traceback.print_exc()
        return jsonify({"error": str(e)}), 500


# =========================================================
# CACHE WARM-UP (PRELOAD)
# =========================================================

_WARMUP_STARTED = False

def _warm_up_worker():
    """Arka planda kritik bolgeler icin query + uncertainty + dual_risk cache doldurur."""
    import time as _t

    # Sunucu tamamen ayaga kalksin
    _t.sleep(20)
    print(">>> [Warm-up] Kritik bolge preload basliyor...")

    critical_zones = [
        (40.82,   29.10,  "Marmara"),
        (47.50, -122.50,  "Cascadia"),
        (-12.04, -77.03,  "Lima"),
        (14.60,  121.00,  "Manila"),
        (-33.05, -71.62,  "Valparaiso"),
        (34.05, -118.25,  "San Andreas"),
    ]

    for lat, lon, name in critical_zones:
        # 1) Query cache
        try:
            fetch_best(lat, lon)
            print(f">>> [Warm-up] {name} query cache tamam.")
        except Exception as e:
            print(f">>> [Warm-up] {name} query hata: {e}")

        # 2) Uncertainty result cache
        try:
            with app.test_request_context(f"/api/uncertainty?lat={lat}&lon={lon}"):
                api_uncertainty()
            print(f">>> [Warm-up] {name} uncertainty cache tamam.")
        except Exception as e:
            print(f">>> [Warm-up] {name} uncertainty hata: {e}")

        # 3) Dual risk cache
        try:
            with app.test_request_context(f"/api/dual_risk?lat={lat}&lon={lon}"):
                api_dual_risk()
            print(f">>> [Warm-up] {name} dual_risk cache tamam.")
        except Exception as e:
            print(f">>> [Warm-up] {name} dual_risk hata: {e}")

        # Free tier RAM/CPU'yu zorlamamak icin kisa bekleme
        _t.sleep(2)

    print(">>> [Warm-up] Preload bitti. Server optimize edildi.")


def start_warm_up():
    import os
    import sys
    import threading

    global _WARMUP_STARTED

    if _WARMUP_STARTED:
        return

    if os.environ.get("SEISMOPATTERN_DISABLE_WARMUP") == "1":
        print(">>> [Warm-up] Devre disi (SEISMOPATTERN_DISABLE_WARMUP=1).")
        return

    if "pytest" in sys.modules or os.environ.get("PYTEST_CURRENT_TEST"):
        print(">>> [Warm-up] Test modunda atlandi.")
        return

    _WARMUP_STARTED = True
    t = threading.Thread(target=_warm_up_worker, daemon=True)
    t.start()


start_warm_up()
if __name__ == "__main__":
    print("=" * 50)
    print("SeismoPattern v4")
    print(f"ISC aktif: {HAS_ISC}")
    print(f"Modeller : {list(MODELS.keys())}")
    print("http://127.0.0.1:5000")
    print("=" * 50)
    app.run(host="0.0.0.0", port=5000, debug=False)
