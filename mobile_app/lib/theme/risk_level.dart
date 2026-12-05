/// Risk seviyeleri enum ve yardımcı extension'lar
library;

import 'package:flutter/material.dart';
import 'app_theme.dart';

/// Risk seviyeleri enum
enum RiskLevel {
  critical,
  high,
  medium,
  attention,
  low,
  unknown,
}

/// RiskLevel extension for helper methods
extension RiskLevelExtension on RiskLevel {
  String get label {
    switch (this) {
      case RiskLevel.critical:
        return 'KRİTİK';
      case RiskLevel.high:
        return 'YÜKSEK';
      case RiskLevel.medium:
        return 'ORTA';
      case RiskLevel.attention:
        return 'DİKKAT';
      case RiskLevel.low:
        return 'DÜŞÜK';
      case RiskLevel.unknown:
        return 'BİLİNMİYOR';
    }
  }

  String get shortLabel {
    switch (this) {
      case RiskLevel.critical:
        return 'K';
      case RiskLevel.high:
        return 'Y';
      case RiskLevel.medium:
        return 'O';
      case RiskLevel.attention:
        return 'D';
      case RiskLevel.low:
        return 'D';
      case RiskLevel.unknown:
        return '?';
    }
  }

  Color get color {
    switch (this) {
      case RiskLevel.critical:
        return AppTheme.criticalRed;
      case RiskLevel.high:
        return AppTheme.highOrange;
      case RiskLevel.medium:
        return AppTheme.mediumAmber;
      case RiskLevel.attention:
        return AppTheme.attentionAmber;
      case RiskLevel.low:
        return AppTheme.lowGreen;
      case RiskLevel.unknown:
        return const Color(0xFF757575);
    }
  }

  double get threshold {
    switch (this) {
      case RiskLevel.critical:
        return 0.75;
      case RiskLevel.high:
        return 0.60;
      case RiskLevel.medium:
        return 0.45;
      case RiskLevel.attention:
        return 0.30;
      case RiskLevel.low:
        return 0.0;
      case RiskLevel.unknown:
        return double.nan;
    }
  }

  IconData get icon {
    switch (this) {
      case RiskLevel.critical:
        return Icons.error_outline;
      case RiskLevel.high:
        return Icons.warning_amber_rounded;
      case RiskLevel.medium:
        return Icons.priority_high;
      case RiskLevel.attention:
        return Icons.info_outline;
      case RiskLevel.low:
        return Icons.check_circle_outline;
      case RiskLevel.unknown:
        return Icons.help_outline;
    }
  }
}