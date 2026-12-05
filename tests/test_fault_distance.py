import json

from fault_distance import FaultDatabase


def test_nearest_fault_returns_real_geometry_and_catalog_metadata(tmp_path):
    source = {
        "type": "FeatureCollection",
        "features": [
            {
                "type": "Feature",
                "properties": {
                    "fs_name": "Test segment",
                    "catalog_id": "TEST-01",
                    "catalog_name": "Test regional catalog",
                    "slip_type": "Dextral",
                    "net_slip_rate": "(2.5,1.0,4.0)",
                    "epistemic_quality": "2",
                },
                "geometry": {
                    "type": "LineString",
                    "coordinates": [[29.0, 40.0], [30.0, 40.0]],
                },
            }
        ],
    }
    path = tmp_path / "faults.geojson"
    path.write_text(json.dumps(source), encoding="utf-8")

    database = FaultDatabase(path)
    nearest = database.find_nearest(40.01, 29.5, max_dist_km=10, max_results=1)

    assert len(nearest) == 1
    fault = nearest[0]
    assert fault["name"] == "Test segment"
    assert fault["catalog_id"] == "TEST-01"
    assert fault["catalog_name"] == "Test regional catalog"
    assert fault["slip_type"] == "STRIKE_SLIP"
    assert fault["slip_rate"] == 2.5
    assert fault["slip_rate_raw"] == "(2.5,1.0,4.0)"
    assert fault["geometry"] == {
        "type": "LineString",
        "coordinates": [[29.0, 40.0], [30.0, 40.0]],
    }
    assert fault["epistemic_quality"] == "2"
