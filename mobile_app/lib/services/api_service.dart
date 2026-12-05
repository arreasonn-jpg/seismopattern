import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/zone_model.dart';

class ApiService {
  Future<Map<String, dynamic>> fetchStatus() async {
    final uri = Uri.parse('${AppConfig.baseUrl}${AppConfig.statusPath}');
    final response = await http.get(uri).timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw Exception(
        'Status request failed (${response.statusCode}): ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }

    return {'data': decoded};
  }

  Future<List<ZoneModel>> fetchZones() async {
    final uri = Uri.parse('${AppConfig.baseUrl}${AppConfig.zonesPath}');
    final response = await http.get(uri).timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw Exception(
        'Zones request failed (${response.statusCode}): ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body);
    final List<ZoneModel> zones = [];

    if (decoded is List) {
      for (final item in decoded) {
        if (item is Map) {
          zones.add(ZoneModel.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    } else if (decoded is Map<String, dynamic>) {
      final nested = decoded['zones'] ?? decoded['data'] ?? decoded['items'];

      if (nested is List) {
        for (final item in nested) {
          if (item is Map) {
            zones.add(ZoneModel.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      } else if (nested is Map) {
        _mapToZones(Map<String, dynamic>.from(nested), zones);
      } else {
        _mapToZones(decoded, zones);
      }
    }

    zones.sort(
      (a, b) =>
          a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
    );

    return zones;
  }

  void _mapToZones(Map<String, dynamic> map, List<ZoneModel> zones) {
    map.forEach((key, value) {
      if (value is Map) {
        final data = Map<String, dynamic>.from(value);
        data.putIfAbsent('id', () => key);
        zones.add(ZoneModel.fromJson(data));
      }
    });
  }


  /// Historical feature snapshot anchored to a user-selected reference date.
  /// The backend returns catalog-derived features and provenance metadata.
  Future<Map<String, dynamic>> fetchHistorical({
    required double lat,
    required double lon,
    required String refDate,
    double radiusKm = 300,
    double minMag = 2.5,
  }) async {
    final uri = Uri.parse('${AppConfig.baseUrl}/api/historical');
    final response = await http.post(
      uri,
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'lat': lat,
        'lon': lon,
        'ref_date': refDate,
        'radius_km': radiusKm,
        'min_mag': minMag,
      }),
    ).timeout(const Duration(seconds: 180));
    if (response.statusCode != 200) {
      throw Exception('Historical analysis failed (${response.statusCode})');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) return decoded;
    throw Exception('Historical API returned an unexpected format');
  }

  /// Raw observed USGS ComCat events for a coordinate-filtered time window.
  /// Kept separate from the model feature endpoint to preserve provenance.
  Future<Map<String, dynamic>> fetchCatalog({
    required double lat,
    required double lon,
    DateTime? startTime,
    DateTime? endTime,
    double radiusKm = 300,
    double minMag = 2.5,
    int limit = 20000,
  }) async {
    final now = DateTime.now().toUtc();
    final end = (endTime ?? now).toUtc();
    final start = (startTime ?? end.subtract(const Duration(days: 365))).toUtc();
    final uri = Uri.parse('${AppConfig.baseUrl}/api/catalog').replace(
      queryParameters: {
        'lat': lat.toString(),
        'lon': lon.toString(),
        'radius_km': radiusKm.toString(),
        'min_mag': minMag.toString(),
        'starttime': start.toIso8601String(),
        'endtime': end.toIso8601String(),
        'limit': limit.toString(),
      },
    );
    final response = await http.get(uri).timeout(const Duration(seconds: 60));
    if (response.statusCode != 200) {
      throw Exception('Catalog request failed (${response.statusCode})');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) return decoded;
    throw Exception('Catalog API returned an unexpected format');
  }

  Future<Map<String, dynamic>> fetchFaultInfo({
    required double lat,
    required double lon,
  }) async {
    final uri = Uri.parse('${AppConfig.baseUrl}/api/faults').replace(
      queryParameters: {'lat': lat.toString(), 'lon': lon.toString()},
    );
    final response = await http.get(uri).timeout(const Duration(seconds: 45));
    if (response.statusCode != 200) {
      throw Exception('Fault information unavailable (${response.statusCode})');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) return decoded;
    throw Exception('Fault API returned an unexpected format');
  }

  Future<Map<String, dynamic>> fetchUncertainty({
    required double lat,
    required double lon,
  }) async {
    final uri = Uri.parse(
      '${AppConfig.baseUrl}${AppConfig.uncertaintyPath}',
    ).replace(queryParameters: {'lat': lat.toString(), 'lon': lon.toString()});

    final response = await http.get(uri).timeout(const Duration(seconds: 180));

    if (response.statusCode != 200) {
      throw Exception(
        'Uncertainty request failed (${response.statusCode}): ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }

    return {'data': decoded};
  }

  Future<Map<String, dynamic>> startPdfGeneration({
    required double lat,
    required double lon,
    String? refDate,
  }) async {
    final params = <String, String>{
      'lat': lat.toStringAsFixed(4),
      'lon': lon.toStringAsFixed(4),
    };
    if (refDate != null) params['ref_date'] = refDate;
    final uri = Uri.parse(
      '${AppConfig.baseUrl}/api/pdf/start',
    ).replace(queryParameters: params);
    final response = await http.get(uri).timeout(const Duration(seconds: 60));
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getPdfStatus({
    required double lat,
    required double lon,
    String? refDate,
  }) async {
    final params = <String, String>{
      'lat': lat.toStringAsFixed(4),
      'lon': lon.toStringAsFixed(4),
    };
    if (refDate != null) params['ref_date'] = refDate;
    final uri = Uri.parse(
      '${AppConfig.baseUrl}/api/pdf/status',
    ).replace(queryParameters: params);
    final response = await http.get(uri).timeout(const Duration(seconds: 60));
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  String getPdfDownloadUrl({
    required double lat,
    required double lon,
    String? refDate,
  }) {
    final params = <String, String>{
      'lat': lat.toStringAsFixed(4),
      'lon': lon.toStringAsFixed(4),
    };
    if (refDate != null) params['ref_date'] = refDate;
    return Uri.parse(
      '${AppConfig.baseUrl}/api/pdf',
    ).replace(queryParameters: params).toString();
  }

  Future<Map<String, dynamic>> fetchDualRisk({
    required double lat,
    required double lon,
    String? refDate,
  }) async {
    final params = <String, String>{
      'lat': lat.toStringAsFixed(4),
      'lon': lon.toStringAsFixed(4),
    };
    if (refDate != null) params['ref_date'] = refDate;
    final uri = Uri.parse(
      '${AppConfig.baseUrl}/api/dual_risk',
    ).replace(queryParameters: params);
    final response = await http.get(uri).timeout(const Duration(seconds: 180));
    if (response.statusCode != 200) {
      throw Exception('Dual risk hatasi (${response.statusCode})');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Omori-Utsu artci sonimleme analizi.
  /// ref_date: ana sok tarihi (ISO format YYYY-MM-DD veya tam ISO).
  Future<Map<String, dynamic>> fetchOmori({
    required double lat,
    required double lon,
    required String refDate,
    int radiusKm = 150,
    int days = 30,
    double minMag = 3.0,
  }) async {
    final base = AppConfig.baseUrl;
    final url = base + '/api/omori?lat=' + lat.toString()
        + '&lon=' + lon.toString()
        + '&ref_date=' + refDate
        + '&radius_km=' + radiusKm.toString()
        + '&days=' + days.toString()
        + '&min_mag=' + minMag.toString();
    final resp = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 60));
    if (resp.statusCode != 200) {
      throw Exception('Omori API hatasi: ' + resp.statusCode.toString());
    }
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> fetchShap() async {
    final url = '${AppConfig.baseUrl}/api/shap';
    final resp = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 30));
    if (resp.statusCode != 200) {
      throw Exception('SHAP API hatasi: ' + resp.statusCode.toString());
    }
    final decoded = jsonDecode(resp.body);
    if (decoded is List) {
      return decoded.cast<Map<String, dynamic>>();
    }
    if (decoded is Map && decoded['value'] is List) {
      return (decoded['value'] as List).cast<Map<String, dynamic>>();
    }
    throw Exception('SHAP yaniti beklenmedik formatta');
  }

  Future<Map<String, dynamic>> fetchDebiased({
    required double lat,
    required double lon,
  }) async {
    final url = '${AppConfig.baseUrl}/api/debiased_predict?lat=${lat.toStringAsFixed(4)}&lon=${lon.toStringAsFixed(4)}';
    final resp = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 120));
    if (resp.statusCode != 200) {
      throw Exception('Debiased API hatasi: ' + resp.statusCode.toString());
    }
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> fetchModelRegistry({
    String modelId = 'seismopattern_v1',
  }) async {
    final uri = Uri.parse(
      '${AppConfig.baseUrl}/api/model/registry',
    ).replace(queryParameters: {'model_id': modelId});
    final response = await http.get(uri).timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception(
        'Model registry request failed (${response.statusCode}): ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }

    return {'data': decoded};
  }

  Future<Map<String, dynamic>> fetchModelMetrics({
    String modelId = 'seismopattern_v1',
    String? method,
  }) async {
    final params = <String, String>{'model_id': modelId};
    if (method != null) params['method'] = method;
    final uri = Uri.parse(
      '${AppConfig.baseUrl}/api/model/metrics',
    ).replace(queryParameters: params);
    final response = await http.get(uri).timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception(
        'Model metrics request failed (${response.statusCode}): ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }

    return {'data': decoded};
  }

}
