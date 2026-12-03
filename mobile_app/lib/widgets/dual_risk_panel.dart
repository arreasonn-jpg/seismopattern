import 'dart:async';
import 'package:flutter/material.dart';
import '../services/api_service.dart';

// Global cache: lat|lon -> {data, timestamp, loading, error}
final Map<String, Map<String, dynamic>> _dualRiskCache =
    <String, Map<String, dynamic>>{};
final Set<String> _dualRiskLoading = <String>{};
const int _dualRiskTtlSec = 3600; // 1 saat cache

class DualRiskPanel extends StatefulWidget {
  final double lat;
  final double lon;
  final String? refDate;

  const DualRiskPanel({
    super.key,
    required this.lat,
    required this.lon,
    this.refDate,
  });

  @override
  State<DualRiskPanel> createState() => _DualRiskPanelState();
}

class _DualRiskPanelState extends State<DualRiskPanel> {
  final _api = ApiService();

  String get _key =>
      '${widget.lat.toStringAsFixed(4)}|${widget.lon.toStringAsFixed(4)}|${widget.refDate ?? ''}';

  Map<String, dynamic>? get _cached {
    final entry = _dualRiskCache[_key];
    if (entry == null) return null;
    final ts = entry['_ts'] as int?;
    if (ts == null) return null;
    final ageMs = DateTime.now().millisecondsSinceEpoch - ts;
    if (ageMs > _dualRiskTtlSec * 1000) {
      _dualRiskCache.remove(_key);
      return null;
    }
    return entry['data'] as Map<String, dynamic>?;
  }

  bool get _isLoading => _dualRiskLoading.contains(_key);

  String? _errorMsg;

  @override
  void initState() {
    super.initState();

    // Cache'te varsa hicbir sey yapma, direkt goster
    if (_cached != null) return;

    // Zaten yukleniyor mu?
    if (_isLoading) {
      _waitForLoad();
      return;
    }

    // Yeni yukleme baslat
    _load();
  }

  Future<void> _waitForLoad() async {
    while (_isLoading && mounted) {
      await Future.delayed(const Duration(milliseconds: 500));
    }
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _load() async {
    _dualRiskLoading.add(_key);
    if (mounted)
      setState(() {
        _errorMsg = null;
      });

    try {
      final r = await _api.fetchDualRisk(
        lat: widget.lat,
        lon: widget.lon,
        refDate: widget.refDate,
      );
      _dualRiskCache[_key] = {
        'data': r,
        '_ts': DateTime.now().millisecondsSinceEpoch,
      };
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.toString();
        });
      }
    } finally {
      _dualRiskLoading.remove(_key);
      if (mounted) setState(() {});
    }
  }

  Color _levelColor(String? level) {
    switch (level) {
      case 'KRITIK':
        return const Color(0xFFf85149);
      case 'YUKSEK':
        return const Color(0xFFe3b341);
      case 'ORTA':
        return const Color(0xFFd29922);
      case 'DIKKAT':
        return const Color(0xFFc69026);
      default:
        return const Color(0xFF3fb950);
    }
  }

  Widget _section(String title, IconData icon, Widget child) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: const Color(0xFF388bfd)),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF388bfd),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }

  Widget _row(String k, String v, {Color? valueColor, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(k, style: const TextStyle(color: Colors.black54)),
          ),
          Expanded(
            flex: 3,
            child: Text(
              v,
              style: TextStyle(
                color: valueColor ?? Colors.black87,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hazardCard(Map<String, dynamic> data) {
    final h = data['horizons'] as Map<String, dynamic>?;
    if (h == null) return const SizedBox.shrink();

    Widget cell(String label, dynamic v) {
      final val = v is num ? '%${v.toStringAsFixed(2)}' : '-';
      return Expanded(
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
            const SizedBox(height: 4),
            Text(
              val,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );
    }

    return _section(
      'Poisson Hazard (Zaman Ufku)',
      Icons.timeline,
      Row(
        children: [
          cell('30 gun', h['30d']),
          cell('90 gun', h['90d']),
          cell('1 yil', h['1y']),
          cell('5 yil', h['5y']),
        ],
      ),
    );
  }

  Widget _longTermCard(Map<String, dynamic> data) {
    final lt = data['long_term'] as Map<String, dynamic>?;
    if (lt == null) return const SizedBox.shrink();

    final level = lt['level'] as String?;
    final score = lt['score'] as num?;
    final factors = (lt['factors'] as List?)?.cast<String>() ?? [];

    return _section(
      'Uzun Vade Segment Riski',
      Icons.warning,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _row(
            'Seviye',
            level ?? '-',
            valueColor: _levelColor(level),
            bold: true,
          ),
          _row(
            'Skor',
            score != null ? '${(score * 100).toStringAsFixed(1)}%' : '-',
          ),
          if (factors.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Faktorler:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
            const SizedBox(height: 4),
            ...factors.map(
              (f) => Padding(
                padding: const EdgeInsets.only(left: 8, top: 2),
                child: Text('- $f', style: const TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _shortTermCard(Map<String, dynamic> data) {
    final st = data['short_term'] as Map<String, dynamic>?;
    if (st == null) return const SizedBox.shrink();

    String pct(dynamic v) =>
        v is num ? '${(v * 100).toStringAsFixed(1)}%' : '-';

    return _section(
      'Kisa Vade Anomali',
      Icons.trending_up,
      Column(
        children: [
          _row('Ham skor', pct(st['st_raw'])),
          _row('Debiased', pct(st['st_debiased'])),
          _row(
            'Ayarlanmis',
            pct(st['st_adjusted']),
            valueColor: _levelColor(st['st_adjusted_level'] as String?),
            bold: true,
          ),
          _row('Guven', st['confidence']?.toString() ?? '-'),
          _row('Tektonik', st['tectonic_class']?.toString() ?? '-'),
        ],
      ),
    );
  }

  Widget _combinedCard(Map<String, dynamic> data) {
    final c = data['combined'] as Map<String, dynamic>?;
    if (c == null) return const SizedBox.shrink();

    final level = c['level'] as String?;
    final score = c['score'] as num?;

    return _section(
      'Nihai Operasyonel Risk',
      Icons.gavel,
      Column(
        children: [
          Center(
            child: Column(
              children: [
                Text(
                  score != null ? '${(score * 100).toStringAsFixed(1)}%' : '-',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: _levelColor(level),
                  ),
                ),
                Text(
                  level ?? '-',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: _levelColor(level),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _row(
            'CFF katkisi',
            '+${((c['cff_boost'] as num?) ?? 0).toStringAsFixed(3)}',
          ),
          _row(
            'NLP katkisi',
            '+${((c['nlp_boost'] as num?) ?? 0).toStringAsFixed(3)}',
          ),
        ],
      ),
    );
  }

  Widget _faultsCard(Map<String, dynamic> data) {
    final f = data['faults'] as Map<String, dynamic>?;
    final nf = (f?['nearest_faults'] as List?) ?? [];
    if (nf.isEmpty) return const SizedBox.shrink();

    return _section(
      'En Yakin Faylar',
      Icons.terrain,
      Column(
        children: nf.take(3).map((fault) {
          final fMap = fault as Map<String, dynamic>;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.black12),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fMap['name']?.toString() ?? 'Unknown',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${((fMap['distance_km'] as num?) ?? 0).toStringAsFixed(2)} km, '
                    '${((fMap['length_km'] as num?) ?? 0).toStringAsFixed(1)} km uzunluk, '
                    '${fMap['slip_type'] ?? '-'}',
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _gpsCard(Map<String, dynamic> data) {
    final g = data['gps'] as Map<String, dynamic>?;
    if (g == null) return const SizedBox.shrink();

    return _section(
      'GPS Deformasyon',
      Icons.satellite_alt,
      Column(
        children: [
          _row(
            'En yakin istasyon',
            '${g['gps_nearest_site'] ?? '-'} (${((g['gps_nearest_dist_km'] as num?) ?? 0).toStringAsFixed(1)} km)',
          ),
          _row(
            'Ort. yatay hiz',
            '${((g['gps_mean_vh_mm_yr'] as num?) ?? 0).toStringAsFixed(1)} mm/yil',
          ),
          _row(
            'Maks yatay hiz',
            '${((g['gps_max_vh_mm_yr'] as num?) ?? 0).toStringAsFixed(2)} mm/yil',
          ),
          _row('Strain rate', '${g['gps_strain_rate'] ?? '-'}'),
          _row('Istasyon sayisi', '${g['gps_n_stations'] ?? '-'}'),
        ],
      ),
    );
  }

  Widget _nlpCard(Map<String, dynamic> data) {
    final n = data['nlp'] as Map<String, dynamic>?;
    final hist = (n?['historical'] as List?) ?? [];
    if (hist.isEmpty) return const SizedBox.shrink();

    return _section(
      'Tarihsel Oncüler',
      Icons.history_edu,
      Column(
        children: hist.map((h) {
          final hMap = h as Map<String, dynamic>;
          final types =
              (hMap['precursor_types'] as List?)?.cast<String>() ?? [];
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hMap['event']?.toString() ?? '-',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                Text(
                  '${hMap['date'] ?? '-'}, ${((hMap['distance_km'] as num?) ?? 0).toStringAsFixed(1)} km',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
                if (types.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: types
                        .map(
                          (t) => Chip(
                            label: Text(
                              t,
                              style: const TextStyle(fontSize: 10),
                            ),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _cached;

    if (data != null) {
      return Column(
        children: [
          _combinedCard(data),
          _hazardCard(data),
          _longTermCard(data),
          _shortTermCard(data),
          _faultsCard(data),
          _gpsCard(data),
          _nlpCard(data),
        ],
      );
    }

    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: Column(
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text(
                'Detayli analiz yukleniyor... (30-60 sn)',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
        ),
      );
    }

    if (_errorMsg != null) {
      return Card(
        color: const Color(0xFFfff3e0),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.orange),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Detayli analiz alinamadi: $_errorMsg',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              TextButton(onPressed: _load, child: const Text('Tekrar')),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
