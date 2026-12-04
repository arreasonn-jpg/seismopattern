"""
P1 regression tests: ISC/USGS dedup (haversine + source priority) and
model registry metadata (hash refresh, calibrated feature set, experiment_id).
"""

import pandas as pd
import pytest

from isc_fetch_v2 import deduplicate, haversine_km
from model_registry import (
    ModelRegistry, ModelArtifact, ModelRegistryEntry,
)
from pathlib import Path
import json


# ---------------------------------------------------------------------------
# ISC/USGS dedup
# ---------------------------------------------------------------------------

def _frame(rows):
    return pd.DataFrame(rows).sort_values("time").reset_index(drop=True)


def test_haversine_is_latitude_correct():
    # 1 derece boylam ~ 111 km ekvatorda, ~ 38 km 70N enlemde.
    eq = haversine_km(0, 0, 0, 1)
    high = haversine_km(70, 20, 70, 21)
    assert 100 < eq < 120
    assert 35 < high < 42
    assert high < eq


def test_dedup_merges_isc_usgs_duplicate_keeps_isc():
    base = "2020-01-01 00:00:00"
    df = _frame([
        {"time": pd.Timestamp(base), "lat": 40.0, "lon": 29.0,
         "magnitude": 6.0, "source": "USGS"},
        {"time": pd.Timestamp(base) + pd.Timedelta(seconds=20),
         "lat": 40.01, "lon": 29.01, "magnitude": 6.1, "source": "ISC"},
    ])
    out = deduplicate(df)
    assert len(out) == 1
    assert out.iloc[0]["source"] == "ISC"


def test_dedup_keeps_time_distant_events():
    base = "2020-01-01 00:00:00"
    df = _frame([
        {"time": pd.Timestamp(base), "lat": 40.0, "lon": 29.0,
         "magnitude": 6.0, "source": "USGS"},
        {"time": pd.Timestamp(base) + pd.Timedelta(seconds=400),
         "lat": 40.0, "lon": 29.1, "magnitude": 6.0, "source": "ISC"},
    ])
    out = deduplicate(df, time_tol=120)
    assert len(out) == 2


def test_dedup_keeps_magnitude_mismatch_separate():
    base = "2020-01-01 00:00:00"
    df = _frame([
        {"time": pd.Timestamp(base), "lat": 40.0, "lon": 29.0,
         "magnitude": 6.0, "source": "USGS"},
        {"time": pd.Timestamp(base) + pd.Timedelta(seconds=20),
         "lat": 40.01, "lon": 29.01, "magnitude": 8.5, "source": "ISC"},
    ])
    out = deduplicate(df, mag_tol=0.4)
    assert len(out) == 2


# ---------------------------------------------------------------------------
# Model registry metadata
# ---------------------------------------------------------------------------

def test_registry_exposes_experiment_id_and_calibrated_features(tmp_path):
    # Ucuz yollu: model_registry.json dogrudan okunup schema dogrulansin
    reg_path = Path("output/models/model_registry.json")
    if not reg_path.exists():
        pytest.skip("registry artifact yok")
    data = json.loads(reg_path.read_text(encoding="utf-8"))
    entry = data["seismopattern_v1"]
    cal = [a for a in entry["artifacts"] if a["model_type"] == "CALIBRATED"]
    assert cal, "CALIBRATED artifact mevcut olmali"
    # Kalibre model feature listesi artik bos DEGIL (P0/P1 duzeltmesi)
    assert cal[0]["feature_count"] > 0
    assert cal[0]["feature_names"]
    # Her validation sonucu experiment_id tasir
    ids = [v.get("experiment_id") for v in entry["validation_results"]]
    assert all(ids)


def test_registry_hash_refresh_detects_changes(tmp_path):
    from model_registry import compute_file_hash
    reg = ModelRegistry(tmp_path / "reg.json")
    art_file = tmp_path / "model.joblib"
    art_file.write_bytes(b"v1")
    entry = ModelRegistryEntry(
        model_id="m1", version="1.0.0", description="d",
        pattern_types={},
        artifacts=[ModelArtifact(
            path=str(art_file), sha256=compute_file_hash(art_file),
            size_bytes=art_file.stat().st_size, model_type="X",
            feature_count=0, feature_names=[], training_timestamp=None)],
        dataset=None,
        validation_results=[],
    )
    reg.register_model(entry)

    # hash degismedi -> changed=False
    res = reg.refresh_artifact_hashes()
    assert res["changed"] is False

    # dosyayi degistir -> hash farklaniyor
    art_file.write_bytes(b"v2-different-content")
    res2 = reg.refresh_artifact_hashes()
    assert res2["changed"] is True
    new_entry = reg.get_model("m1")
    assert new_entry.version != "1.0.0"
