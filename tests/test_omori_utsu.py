"""
Omori-Utsu modul testleri
==========================
- Sentetik katalog ile fit dogrulama
- Fixture (Marmara 1999) ile fit dogrulama
- Edge case'ler (yetersiz event, negatif zaman, vb.)
- Matematik fonksiyon testleri
"""

import json
import math
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

import numpy as np
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from scripts.omori_utsu import (
    omori_rate,
    omori_integral,
    fit_omori,
    HISTORICAL_P_MEAN,
    HISTORICAL_P_STD,
    MIN_EVENTS,
)


# ===================================================================
# 1. Temel matematik fonksiyonlari
# ===================================================================

class TestOmoriRate:

    def test_basic_values(self):
        rate = omori_rate(0.0, K=10.0, c=0.1, p=1.0)
        assert abs(rate - 100.0) < 1e-6

    def test_decay_over_time(self):
        r1 = omori_rate(1.0, K=10.0, c=0.1, p=1.2)
        r2 = omori_rate(10.0, K=10.0, c=0.1, p=1.2)
        r3 = omori_rate(100.0, K=10.0, c=0.1, p=1.2)
        assert r1 > r2 > r3

    def test_higher_p_faster_decay(self):
        r_low = omori_rate(5.0, K=10.0, c=0.1, p=0.8)
        r_high = omori_rate(5.0, K=10.0, c=0.1, p=1.5)
        assert r_low > r_high

    def test_negative_time_raises(self):
        with pytest.raises(ValueError, match="negatif"):
            omori_rate(-1.0, K=10.0, c=0.1, p=1.0)


class TestOmoriIntegral:

    def test_positive_result(self):
        val = omori_integral(0.0, 10.0, K=5.0, c=0.1, p=1.1)
        assert val > 0

    def test_p_equals_one(self):
        K, c = 5.0, 0.1
        val = omori_integral(0.0, 10.0, K=K, c=c, p=1.0)
        expected = K * math.log((10.0 + c) / (0.0 + c))
        assert abs(val - expected) < 1e-6

    def test_longer_window_more_events(self):
        v1 = omori_integral(0.0, 5.0, K=10.0, c=0.1, p=1.1)
        v2 = omori_integral(0.0, 30.0, K=10.0, c=0.1, p=1.1)
        assert v2 > v1

    def test_invalid_window_raises(self):
        with pytest.raises(ValueError):
            omori_integral(10.0, 5.0, K=10.0, c=0.1, p=1.0)

    def test_negative_time_raises(self):
        with pytest.raises(ValueError, match="negatif"):
            omori_integral(-1.0, 5.0, K=10.0, c=0.1, p=1.0)


# ===================================================================
# 2. Sentetik katalog ile fit testi
# ===================================================================

class TestFitOmoriSynthetic:

    @pytest.fixture
    def synthetic_catalog(self):
        rng = np.random.default_rng(42)
        main_t = datetime(2024, 1, 1, 0, 0, 0, tzinfo=timezone.utc)

        p_true, c_true, T_win = 1.1, 0.05, 30.0
        n_syn = 150
        u = rng.uniform(0, 1, size=n_syn)
        exponent = 1.0 - p_true
        t_syn = ((c_true ** exponent + u * (
            (T_win + c_true) ** exponent - c_true ** exponent
        )) ** (1.0 / exponent)) - c_true
        t_syn = t_syn[(t_syn > 1e-4) & (t_syn < T_win)]

        events = [
            {"time": main_t + timedelta(days=float(dt)), "mag": 3.5}
            for dt in t_syn
        ]
        return events, main_t

    def test_fit_succeeds(self, synthetic_catalog):
        events, main_t = synthetic_catalog
        result = fit_omori(events, main_t, min_mag=3.0, fit_window_days=30.0)
        assert result["ok"] is True

    def test_p_recovery(self, synthetic_catalog):
        events, main_t = synthetic_catalog
        result = fit_omori(events, main_t, min_mag=3.0, fit_window_days=30.0)
        p_hat = result["fit"]["p"]
        assert 0.8 < p_hat < 1.4, f"p_hat={p_hat}, beklenen ~1.1"

    def test_c_positive(self, synthetic_catalog):
        events, main_t = synthetic_catalog
        result = fit_omori(events, main_t, min_mag=3.0, fit_window_days=30.0)
        assert result["fit"]["c"] > 0

    def test_expected_counts_positive(self, synthetic_catalog):
        events, main_t = synthetic_catalog
        result = fit_omori(events, main_t, min_mag=3.0, fit_window_days=30.0)
        for key in ["next_1d", "next_7d", "next_30d"]:
            assert result["expected"][key] > 0

    def test_aic_bic_exist(self, synthetic_catalog):
        events, main_t = synthetic_catalog
        result = fit_omori(events, main_t, min_mag=3.0, fit_window_days=30.0)
        assert "aic" in result["fit"]
        assert "bic" in result["fit"]
        assert isinstance(result["fit"]["aic"], float)


# ===================================================================
# 3. Fixture testi (Marmara 1999)
# ===================================================================

class TestFitOmoriMarmara:

    @pytest.fixture
    def marmara_catalog(self):
        fixture_path = Path(__file__).parent / "fixtures" / "marmara_1999_aftershocks.json"
        if not fixture_path.exists():
            pytest.skip(f"Fixture bulunamadi: {fixture_path}")

        with open(fixture_path, "r", encoding="utf-8-sig") as f:
            events = json.load(f)

        main_t = datetime(1999, 8, 17, 0, 1, 0, tzinfo=timezone.utc)
        return events, main_t

    def test_fit_succeeds(self, marmara_catalog):
        events, main_t = marmara_catalog
        result = fit_omori(events, main_t, min_mag=3.0, fit_window_days=30.0)
        assert result["ok"] is True

    def test_p_in_valid_range(self, marmara_catalog):
        events, main_t = marmara_catalog
        result = fit_omori(events, main_t, min_mag=3.0, fit_window_days=30.0)
        p = result["fit"]["p"]
        assert 0.5 < p < 2.5, f"p={p} gecersiz aralik"

    def test_p_deviation_has_status(self, marmara_catalog):
        events, main_t = marmara_catalog
        result = fit_omori(events, main_t, min_mag=3.0, fit_window_days=30.0)
        assert result["p_deviation"]["status"] in [
            "normal", "slower_decay_than_typical", "faster_decay_than_typical"
        ]

    def test_n_events_correct(self, marmara_catalog):
        events, main_t = marmara_catalog
        result = fit_omori(events, main_t, min_mag=3.0, fit_window_days=30.0)
        assert result["n_events"] == 28


# ===================================================================
# 4. Edge case'ler
# ===================================================================

class TestFitOmoriEdgeCases:

    def test_insufficient_events(self):
        main_t = datetime(2024, 1, 1, tzinfo=timezone.utc)
        events = [
            {"time": main_t + timedelta(hours=i), "mag": 3.5}
            for i in range(1, 5)
        ]
        result = fit_omori(events, main_t, min_mag=3.0)
        assert result["ok"] is False
        assert result["reason"] == "insufficient_events"

    def test_all_below_min_mag(self):
        main_t = datetime(2024, 1, 1, tzinfo=timezone.utc)
        events = [
            {"time": main_t + timedelta(hours=i), "mag": 2.0}
            for i in range(1, 30)
        ]
        result = fit_omori(events, main_t, min_mag=3.0)
        assert result["ok"] is False
        assert result["reason"] == "insufficient_events"

    def test_events_before_main_shock_ignored(self):
        main_t = datetime(2024, 1, 1, tzinfo=timezone.utc)
        events = [
            {"time": main_t - timedelta(hours=i), "mag": 4.0}
            for i in range(1, 30)
        ]
        result = fit_omori(events, main_t, min_mag=3.0)
        assert result["ok"] is False

    def test_naive_datetime_handled(self):
        main_t = datetime(2024, 1, 1)
        events = [
            {"time": main_t + timedelta(minutes=i * 10), "mag": 3.5}
            for i in range(1, 20)
        ]
        result = fit_omori(events, main_t, min_mag=3.0, fit_window_days=1.0)
        assert result["ok"] is True

    def test_string_datetime_handled(self):
        main_t = datetime(2024, 1, 1, tzinfo=timezone.utc)
        events = [
            {"time": f"2024-01-01T{i:02d}:00:00Z", "mag": 3.5}
            for i in range(1, 20)
        ]
        result = fit_omori(events, main_t, min_mag=3.0, fit_window_days=1.0)
        assert result["ok"] is True

    def test_missing_fields_skipped(self):
        main_t = datetime(2024, 1, 1, tzinfo=timezone.utc)
        events = [
            {"mag": 3.5},
            {"time": main_t},
            {},
        ] + [
            {"time": main_t + timedelta(hours=i), "mag": 3.5}
            for i in range(1, 20)
        ]
        result = fit_omori(events, main_t, min_mag=3.0, fit_window_days=1.0)
        assert result["ok"] is True

    def test_empty_events_list(self):
        main_t = datetime(2024, 1, 1, tzinfo=timezone.utc)
        result = fit_omori([], main_t, min_mag=3.0)
        assert result["ok"] is False