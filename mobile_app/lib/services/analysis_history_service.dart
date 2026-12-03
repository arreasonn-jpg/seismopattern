import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Kullanicinin son yaptigi analizleri hatirlar (localStorage / SharedPreferences).
/// Max 5 kayit tutar, LRU (son bakilan en ustte).
class AnalysisHistoryService {
  static const String _key = 'seismopattern_analysis_history_v1';
  static const int _maxItems = 5;

  /// Kayitli tum analizleri getir. En yeni ilk sirada.
  Future<List<AnalysisHistoryItem>> getAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];

    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => AnalysisHistoryItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Yeni bir analiz kaydet.
  /// Ayni koordinat varsa gunceller (en uste tasir).
  Future<void> add({
    required double lat,
    required double lon,
    String? label,
  }) async {
    final all = await getAll();

    // Ayni koordinatlari cikar (3 ondalik toleransla)
    all.removeWhere(
      (item) =>
          (item.lat - lat).abs() < 0.001 && (item.lon - lon).abs() < 0.001,
    );

    // En basa ekle
    all.insert(
      0,
      AnalysisHistoryItem(
        lat: lat,
        lon: lon,
        label: label,
        timestamp: DateTime.now().millisecondsSinceEpoch,
      ),
    );

    // Max sayiyi asma
    final trimmed = all.take(_maxItems).toList();

    final prefs = await SharedPreferences.getInstance();
    final jsonList = trimmed.map((i) => i.toJson()).toList();
    await prefs.setString(_key, jsonEncode(jsonList));
  }

  /// Tum gecmisi sil.
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

class AnalysisHistoryItem {
  final double lat;
  final double lon;
  final String? label;
  final int timestamp;

  const AnalysisHistoryItem({
    required this.lat,
    required this.lon,
    required this.timestamp,
    this.label,
  });

  DateTime get dateTime =>
      DateTime.fromMillisecondsSinceEpoch(timestamp);

  String get timeAgo {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inMinutes < 1) return 'az once';
    if (diff.inMinutes < 60) return diff.inMinutes.toString() + ' dk once';
    if (diff.inHours < 24) return diff.inHours.toString() + ' sa once';
    if (diff.inDays < 7) return diff.inDays.toString() + ' gun once';
    return dateTime.day.toString() + '/' + dateTime.month.toString();
  }

  String get displayLabel {
    if (label != null && label!.isNotEmpty) return label!;
    return lat.toStringAsFixed(3) + ', ' + lon.toStringAsFixed(3);
  }

  Map<String, dynamic> toJson() => {
        'lat': lat,
        'lon': lon,
        'label': label,
        'timestamp': timestamp,
      };

  factory AnalysisHistoryItem.fromJson(Map<String, dynamic> json) {
    return AnalysisHistoryItem(
      lat: (json['lat'] as num).toDouble(),
      lon: (json['lon'] as num).toDouble(),
      label: json['label'] as String?,
      timestamp: (json['timestamp'] as num).toInt(),
    );
  }
}
