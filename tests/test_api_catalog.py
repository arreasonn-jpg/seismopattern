from datetime import datetime, timezone

import pytest

import app as app_module


@pytest.fixture
def client():
    app_module.app.config['TESTING'] = True
    with app_module.app.test_client() as test_client:
        yield test_client


class FakeUSGSResponse:
    def raise_for_status(self):
        return None

    def json(self):
        return {
            "features": [
                {
                    "id": "usgs-test-1",
                    "properties": {
                        "time": int(datetime(2026, 1, 1, tzinfo=timezone.utc).timestamp() * 1000),
                        "mag": 4.2,
                        "magType": "mw",
                        "place": "Test location",
                    },
                    "geometry": {
                        "coordinates": [29.0, 40.0, 12.5],
                    },
                }
            ]
        }


def test_catalog_endpoint_returns_observed_usgs_events(client, monkeypatch):
    calls = {}

    def fake_get(url, params, timeout):
        calls.update({"url": url, "params": params, "timeout": timeout})
        return FakeUSGSResponse()

    monkeypatch.setattr(app_module.requests, "get", fake_get)

    response = client.get(
        "/api/catalog?lat=40&lon=29&starttime=2025-12-31&endtime=2026-01-02&min_mag=2.5"
    )

    assert response.status_code == 200
    data = response.get_json()
    assert data["ok"] is True
    assert data["source"] == "USGS ComCat FDSN Event API"
    assert data["event_count"] == 1
    assert data["events"][0]["id"] == "usgs-test-1"
    assert data["events"][0]["magnitude"] == 4.2
    assert data["events"][0]["latitude"] == 40.0
    assert data["events"][0]["depth_km"] == 12.5
    assert calls["params"]["format"] == "geojson"


def test_catalog_endpoint_rejects_invalid_coordinates(client):
    response = client.get("/api/catalog?lat=91&lon=29")
    assert response.status_code == 400
    assert "lat/lon" in response.get_json()["error"]


def test_catalog_endpoint_rejects_windows_over_three_years(client):
    response = client.get(
        "/api/catalog?lat=40&lon=29&starttime=2020-01-01&endtime=2024-01-01"
    )
    assert response.status_code == 400
    assert "1095" in response.get_json()["error"]
