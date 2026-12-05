import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/models/zone_model.dart';

void main() {
  test('missing score and risk label stay unknown', () {
    final zone = ZoneModel.fromJson({
      'id': 'missing-risk',
      'coupling_ratio': 0.8,
      'slip_deficit_m': 3.0,
    });

    expect(zone.riskLevelDisplay, 'BILINMIYOR');
    expect(zone.riskSortKey, 0.0);
  });

  test('score thresholds match the risk legend', () {
    expect(
      ZoneModel.fromJson({'id': 'critical', 'segment_risk_score': 0.75})
          .riskLevelDisplay,
      'KRITIK',
    );
    expect(
      ZoneModel.fromJson({'id': 'high', 'segment_risk_score': 0.60})
          .riskLevelDisplay,
      'YUKSEK',
    );
    expect(
      ZoneModel.fromJson({'id': 'medium', 'segment_risk_score': 0.45})
          .riskLevelDisplay,
      'ORTA',
    );
    expect(
      ZoneModel.fromJson({'id': 'attention', 'segment_risk_score': 0.30})
          .riskLevelDisplay,
      'DIKKAT',
    );
    expect(
      ZoneModel.fromJson({'id': 'low', 'segment_risk_score': 0.29})
          .riskLevelDisplay,
      'DUSUK',
    );
  });

  test('non-finite and out-of-range scores stay unknown', () {
    expect(
      ZoneModel.fromJson({'id': 'negative', 'segment_risk_score': -0.1})
          .riskLevelDisplay,
      'BILINMIYOR',
    );
    expect(
      ZoneModel.fromJson({'id': 'above-one', 'segment_risk_score': 1.1})
          .riskLevelDisplay,
      'BILINMIYOR',
    );
    expect(
      ZoneModel.fromJson({'id': 'above-one-sort', 'segment_risk_score': 1.1})
          .riskSortKey,
      0.0,
    );
  });

  test('explicit backend risk label takes precedence over numeric score', () {
    final zone = ZoneModel.fromJson({
      'id': 'backend-label',
      'segment_risk_level': 'KRITIK',
      'segment_risk_score': 0.12,
    });

    expect(zone.riskLevelDisplay, 'KRITIK');
  });
}
