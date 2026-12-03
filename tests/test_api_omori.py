"""
/api/omori endpoint testleri
- Flask test client
- Network yok
- fetch_best monkeypatch
- omori_fit_func monkeypatch
"""

import importlib
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
app_module = importlib.import_module("app")


@pytest.fixture(autouse=True)
def clear_omori_cache():
    app_module._OMORI_CACHE.clear()
    yield
    app_module._OMORI_CACHE.clear()


@pytest.fixture
def client():
    app_module.app.config["TESTING"] = True
    with app_module.app.test_client() as client:
        yield client


def _make_events(n=20, main_time=None, step_minutes=30, mag=3.5):
    if main_time is None:
        main_time = datetime(1999, 8, 17, 0, 0, 0, tzinfo=timezone.utc)

    return [
        {
            "time": main_time + timedelta(minutes=step_minutes * i),
            "mag": mag,
        }
        for i in range(1, n + 1)
    ]


def _fake_fit_result():
    return {
        "ok": True,
        "n_events": 20,
        "main_event_time": "1999-08-17T00:00:00+00:00",
        "window_days": 30.0,
        "min_mag": 3.0,
        "fit": {
            "K": 12.34,
            "c": 0.08,
            "p": 1.11,
            "log_likelihood": -91.33,
            "aic": 188.66,
            "bic": 193.87,
        },
        "expected": {
            "next_1d": 3.2,
            "next_7d": 8.7,
            "next_30d": 16.1,
        },
        "p_deviation": {
            "historical_mean": 1.1,
            "historical_std": 0.2,
            "z_score": 0.05,
            "status": "normal",
            "interpretation": "p-degeri tipik aralikta.",
        },
        "diagnostics": {
            "t_min_days": 0.01,
            "t_max_days": 29.7,
            "optimizer_success": True,
            "optimizer_message": "CONVERGENCE",
        },
    }


class TestApiOmori:

    def test_missing_params_returns_400(self, client):
        resp = client.get("/api/omori?lat=40.76")
        assert resp.status_code == 400
        data = resp.get_json()
        assert "error" in data
        assert "zorunlu" in data["error"]

    def test_invalid_ref_date_returns_400(self, client, monkeypatch):
        monkeypatch.setattr(app_module, "HAS_OMORI", True)
        resp = client.get("/api/omori?lat=40.76&lon=29.97&ref_date=not-a-date")
        assert resp.status_code == 400
        data = resp.get_json()
        assert "ref_date parse hatasi" in data["error"]

    def test_module_disabled_returns_500(self, client, monkeypatch):
        monkeypatch.setattr(app_module, "HAS_OMORI", False)
        resp = client.get("/api/omori?lat=40.76&lon=29.97&ref_date=1999-08-17")
        assert resp.status_code == 500
        data = resp.get_json()
        assert "Omori modulu yuklu degil" in data["error"]

    def test_fetch_failure_returns_500(self, client, monkeypatch):
        monkeypatch.setattr(app_module, "HAS_OMORI", True)

        def fake_fetch_best(lat, lon, radius_km=300, min_mag=2.5, ref_date=None):
            return None, None

        monkeypatch.setattr(app_module, "fetch_best", fake_fetch_best)

        resp = client.get("/api/omori?lat=40.76&lon=29.97&ref_date=1999-08-17")
        assert resp.status_code == 500
        data = resp.get_json()
        assert "Sismik veri alinamadi" in data["error"]

    def test_no_event_data_returns_ok_false(self, client, monkeypatch):
        monkeypatch.setattr(app_module, "HAS_OMORI", True)

        def fake_fetch_best(lat, lon, radius_km=300, min_mag=2.5, ref_date=None):
            return {"dummy": 1}, {}

        monkeypatch.setattr(app_module, "fetch_best", fake_fetch_best)

        resp = client.get("/api/omori?lat=11.111&lon=22.222&ref_date=2099-01-01")
        assert resp.status_code == 200
        data = resp.get_json()
        assert data["ok"] is False
        assert data["reason"] == "no_event_data"

    def test_success_response_with_mocked_events(self, client, monkeypatch):
        monkeypatch.setattr(app_module, "HAS_OMORI", True)
        events = _make_events(n=20)

        def fake_fetch_best(lat, lon, radius_km=300, min_mag=2.5, ref_date=None):
            return {"dummy": 1}, {"events": events}

        def fake_fit(events, main_event_time, min_mag=3.0, fit_window_days=30.0):
            assert len(events) == 20
            return _fake_fit_result()

        monkeypatch.setattr(app_module, "fetch_best", fake_fetch_best)
        monkeypatch.setattr(app_module, "omori_fit_func", fake_fit)

        resp = client.get("/api/omori?lat=40.76&lon=29.97&ref_date=1999-08-17&days=30&min_mag=3.0")
        assert resp.status_code == 200

        data = resp.get_json()
        assert data["ok"] is True
        assert data["lat"] == 40.76
        assert data["lon"] == 29.97
        assert data["radius_km"] == 150
        assert data["catalog_events_total"] == 20
        assert data["cache"] is False
        assert data["fit"]["p"] == 1.11

    def test_cache_hit_skips_second_fetch(self, client, monkeypatch):
        monkeypatch.setattr(app_module, "HAS_OMORI", True)
        events = _make_events(n=20)
        calls = {"fetch_best": 0, "fit": 0}

        def fake_fetch_best(lat, lon, radius_km=300, min_mag=2.5, ref_date=None):
            calls["fetch_best"] += 1
            return {"dummy": 1}, {"events": events}

        def fake_fit(events, main_event_time, min_mag=3.0, fit_window_days=30.0):
            calls["fit"] += 1
            return _fake_fit_result()

        monkeypatch.setattr(app_module, "fetch_best", fake_fetch_best)
        monkeypatch.setattr(app_module, "omori_fit_func", fake_fit)

        url = "/api/omori?lat=40.76&lon=29.97&ref_date=1999-08-17&days=30&min_mag=3.0"

        resp1 = client.get(url)
        assert resp1.status_code == 200
        data1 = resp1.get_json()
        assert data1["cache"] is False

        resp2 = client.get(url)
        assert resp2.status_code == 200
        data2 = resp2.get_json()
        assert data2["cache"] is True
        assert "cache_age_sec" in data2

        assert calls["fetch_best"] == 1
        assert calls["fit"] == 1