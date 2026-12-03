import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class LiveQuake {
  final String id;
  final double lat;
  final double lon;
  final double depth;
  final double magnitude;
  final String magType;
  final String place;
  final DateTime time;
  final DateTime? updated;
  final String url;
  final String detailUrl;
  final String? alert;
  final int? tsunami;
  final int? felt;
  final double? cdi;
  final double? mmi;
  final int? sig;
  final String? status;
  final String? net;
  final String? code;
  final int? nst;
  final double? dmin;
  final double? rms;
  final double? gap;
  final String? types;

  LiveQuake({
    required this.id,
    required this.lat,
    required this.lon,
    required this.depth,
    required this.magnitude,
    required this.magType,
    required this.place,
    required this.time,
    this.updated,
    required this.url,
    required this.detailUrl,
    this.alert,
    this.tsunami,
    this.felt,
    this.cdi,
    this.mmi,
    this.sig,
    this.status,
    this.net,
    this.code,
    this.nst,
    this.dmin,
    this.rms,
    this.gap,
    this.types,
  });

  factory LiveQuake.fromFeature(Map<String, dynamic> feature) {
    final props = feature['properties'] as Map<String, dynamic>;
    final geom = feature['geometry'] as Map<String, dynamic>;
    final coords = (geom['coordinates'] as List).cast<num>();

    DateTime? _parseTime(dynamic v) {
      if (v == null) return null;
      final n = (v as num?)?.toInt();
      if (n == null) return null;
      return DateTime.fromMillisecondsSinceEpoch(n, isUtc: true);
    }

    return LiveQuake(
      id: feature['id']?.toString() ?? '',
      lon: coords[0].toDouble(),
      lat: coords[1].toDouble(),
      depth: coords.length > 2 ? coords[2].toDouble() : 0.0,
      magnitude: (props['mag'] as num?)?.toDouble() ?? 0.0,
      magType: props['magType']?.toString() ?? 'Mw',
      place: props['place']?.toString() ?? 'Bilinmiyor',
      time:
          _parseTime(props['time']) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      updated: _parseTime(props['updated']),
      url: props['url']?.toString() ?? '',
      detailUrl: props['detail']?.toString() ?? '',
      alert: props['alert']?.toString(),
      tsunami: (props['tsunami'] as num?)?.toInt(),
      felt: (props['felt'] as num?)?.toInt(),
      cdi: (props['cdi'] as num?)?.toDouble(),
      mmi: (props['mmi'] as num?)?.toDouble(),
      sig: (props['sig'] as num?)?.toInt(),
      status: props['status']?.toString(),
      net: props['net']?.toString(),
      code: props['code']?.toString(),
      nst: (props['nst'] as num?)?.toInt(),
      dmin: (props['dmin'] as num?)?.toDouble(),
      rms: (props['rms'] as num?)?.toDouble(),
      gap: (props['gap'] as num?)?.toDouble(),
      types: props['types']?.toString(),
    );
  }
}

class UsgsService {
  static const String _baseUrl =
      'https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary';

  Future<List<LiveQuake>> fetchLast24h({double minMag = 2.5}) async {
    final url = Uri.parse('$_baseUrl/all_day.geojson');
    final response = await http.get(url).timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw Exception('USGS hatasi: ${response.statusCode}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final features = (data['features'] as List?) ?? [];

    return features
        .map((f) => LiveQuake.fromFeature(f as Map<String, dynamic>))
        .where((q) => q.magnitude >= minMag)
        .toList()
      ..sort((a, b) => b.time.compareTo(a.time));
  }

  Future<List<LiveQuake>> fetchLastHour({double minMag = 2.5}) async {
    final url = Uri.parse('$_baseUrl/all_hour.geojson');
    final response = await http.get(url).timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw Exception('USGS hatasi: ${response.statusCode}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final features = (data['features'] as List?) ?? [];

    return features
        .map((f) => LiveQuake.fromFeature(f as Map<String, dynamic>))
        .where((q) => q.magnitude >= minMag)
        .toList()
      ..sort((a, b) => b.time.compareTo(a.time));
  }
}
