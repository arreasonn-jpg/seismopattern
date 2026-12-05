import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../services/api_service.dart';

/// Coordinate picker using the same map stack already used by the application.
/// The map only selects a coordinate; it does not imply fault geometry.
class AnalysisMapPicker extends StatelessWidget {
  final double initialLat;
  final double initialLon;

  const AnalysisMapPicker({
    super.key,
    required this.initialLat,
    required this.initialLon,
  });

  static Future<LatLng?> show(
    BuildContext context, {
    required double initialLat,
    required double initialLon,
  }) {
    return showDialog<LatLng>(
      context: context,
      builder: (_) => AnalysisMapPicker(
        initialLat: initialLat,
        initialLon: initialLon,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    LatLng? selected;
    return StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Analiz koordinatını haritadan seç'),
        content: SizedBox(
          width: (MediaQuery.sizeOf(context).width * 0.82).clamp(280.0, 680.0).toDouble(),
          height: (MediaQuery.sizeOf(context).height * 0.62).clamp(300.0, 520.0).toDouble(),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              children: [
                FlutterMap(
                  options: MapOptions(
                    initialCenter: LatLng(initialLat, initialLon),
                    initialZoom: 6,
                    onTap: (_, point) => setDialogState(() => selected = point),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: theme.brightness == Brightness.dark
                          ? 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png'
                          : 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
                      subdomains: const ['a', 'b', 'c', 'd'],
                      userAgentPackageName: 'com.seismopattern.mobile_app',
                    ),
                    MarkerLayer(markers: [
                      Marker(
                        point: selected ?? LatLng(initialLat, initialLon),
                        width: 34,
                        height: 34,
                        child: Icon(
                          Icons.location_on,
                          size: 34,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ]),
                  ],
                ),
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 10,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        selected == null
                            ? 'Haritaya dokunarak koordinat seçin.'
                            : '${selected!.latitude.toStringAsFixed(5)}, ${selected!.longitude.toStringAsFixed(5)}',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Vazgeç'),
          ),
          FilledButton.icon(
            onPressed: selected == null ? null : () => Navigator.pop(context, selected),
            icon: const Icon(Icons.check),
            label: const Text('Koordinatı kullan'),
          ),
        ],
      ),
    );
  }
}

/// Catalog-derived feature profile. Values are shown only when returned by
/// /api/historical; no synthetic time series or interpolated values are used.
class HistoricalFeaturePanel extends StatefulWidget {
  final double lat;
  final double lon;

  const HistoricalFeaturePanel({
    super.key,
    required this.lat,
    required this.lon,
  });

  @override
  State<HistoricalFeaturePanel> createState() => _HistoricalFeaturePanelState();
}

class _HistoricalFeaturePanelState extends State<HistoricalFeaturePanel> {
  final ApiService _api = ApiService();
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _data;

  double? _number(Map<String, dynamic> source, String key) {
    final value = source[key];
    return value is num ? value.toDouble() : double.tryParse('$value');
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final now = DateTime.now();
    final refDate = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    try {
      final result = await _api.fetchHistorical(
        lat: widget.lat,
        lon: widget.lon,
        refDate: refDate,
      );
      if (!mounted) return;
      setState(() {
        _data = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Widget _metric(BuildContext context, String label, String? value, {String? suffix}) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 5),
          Text(value == null ? 'Veri yok' : '$value${suffix ?? ''}',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final features = (_data?['features'] as Map?)?.cast<String, dynamic>() ?? {};
    final meta = (_data?['meta'] as Map?)?.cast<String, dynamic>() ?? {};
    final counts = [
      _number(features, 'count_0_1y'),
      _number(features, 'count_1_2y'),
      _number(features, 'count_2_3y'),
    ];
    final maxCount = counts.whereType<double>().fold<double>(0, (a, b) => a > b ? a : b);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.timeline),
            const SizedBox(width: 8),
            Expanded(child: Text('Zamansal özellik profili', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
            if (_loading) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            IconButton(
              tooltip: 'Katalog özelliklerini yükle',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
          ]),
          Text('Son üç yıllık katalog pencerelerinden backend tarafından hesaplanan özellikler.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          if (_data == null && !_loading && _error == null)
            OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.query_stats), label: const Text('Tarihsel özellikleri getir')),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) ...[
            Text('Tarihsel veri alınamadı: $_error', style: TextStyle(color: theme.colorScheme.error)),
            TextButton(onPressed: _load, child: const Text('Tekrar dene')),
          ],
          if (_data != null) ...[
            if (_data!['error'] != null)
              Text(_data!['error'].toString(), style: TextStyle(color: theme.colorScheme.error)),
            Row(children: [
              Expanded(child: _metric(context, '0–1 yıl olay', _number(features, 'count_0_1y')?.toStringAsFixed(0))),
              const SizedBox(width: 8),
              Expanded(child: _metric(context, '1–2 yıl olay', _number(features, 'count_1_2y')?.toStringAsFixed(0))),
              const SizedBox(width: 8),
              Expanded(child: _metric(context, '2–3 yıl olay', _number(features, 'count_2_3y')?.toStringAsFixed(0))),
            ]),
            const SizedBox(height: 14),
            Text('Katalog pencereleri arasında olay sayısı', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            ...List.generate(3, (i) {
              final v = counts[i];
              final labels = ['Son 1 yıl', '1–2 yıl önce', '2–3 yıl önce'];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  SizedBox(width: 100, child: Text(labels[i], style: theme.textTheme.bodySmall)),
                  Expanded(child: LinearProgressIndicator(value: maxCount > 0 && v != null ? (v / maxCount).clamp(0.0, 1.0).toDouble() : 0.0, minHeight: 8)),
                  const SizedBox(width: 8),
                  SizedBox(width: 42, child: Text(v?.toStringAsFixed(0) ?? '—', textAlign: TextAlign.end)),
                ]),
              );
            }),
            const Divider(height: 22),
            Row(children: [
              Expanded(child: _metric(context, 'b-değeri · yakın pencere', _number(features, 'w1_b_value')?.toStringAsFixed(3))),
              const SizedBox(width: 8),
              Expanded(child: _metric(context, 'b-değeri · uzak pencere', _number(features, 'w3_b_value')?.toStringAsFixed(3))),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _metric(context, 'Quiescence oranı', _number(features, 'quiescence_ratio')?.toStringAsFixed(3))),
              const SizedBox(width: 8),
              Expanded(child: _metric(context, 'Katalog olay sayısı', meta['n_total']?.toString() ?? meta['n_events']?.toString())),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _metric(context, 'Tamlık eşiği · Mc', _number(meta, 'mc')?.toStringAsFixed(2))),
              const SizedBox(width: 8),
              Expanded(child: _metric(context, 'Olay sayısı · M ≥ Mc', meta['n_above_mc']?.toString())),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _metric(context, 'b-değeri örnek kalitesi', meta['b_quality']?.toString())),
              const SizedBox(width: 8),
              Expanded(child: _metric(context, 'b örnek sayısı', meta['b1_n']?.toString())),
            ]),
            if (meta.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Kaynak: ${meta['source'] ?? 'Backend katalog analizi'} · Referans tarihi: ${meta['ref_date'] ?? 'Bugün'}',
                  style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ],
          const SizedBox(height: 8),
          Text('Yorum: b-değeri, katalog tamlık eşiği (Mc) ve örnek sayısıyla birlikte okunmalıdır. Kaynaklar arası büyüklük belirsizliği ek sapma yaratabilir. Bu görünüm ham olay zaman serisi değildir.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ]),
      ),
    );
  }
}

/// Nearest-fault context, sourced from the existing /api/faults endpoint.
class FaultContextPanel extends StatefulWidget {
  final double lat;
  final double lon;
  const FaultContextPanel({super.key, required this.lat, required this.lon});

  @override
  State<FaultContextPanel> createState() => _FaultContextPanelState();
}

class _FaultContextPanelState extends State<FaultContextPanel> {
  final ApiService _api = ApiService();
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _fault;

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final value = await _api.fetchFaultInfo(lat: widget.lat, lon: widget.lon);
      if (!mounted) return;
      setState(() { _fault = value; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }


  Widget finalFeatures(dynamic raw) {
    if (raw is! Map) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final fields = <String, String>{
      'En yakın fay': raw['nearest_fault_name']?.toString() ?? 'Veri yok',
      'En yakın fay mesafesi': raw['nearest_fault_dist_km'] == null ? 'Veri yok' : '${raw['nearest_fault_dist_km']} km',
      'Baskın fay tipi': raw['dominant_fault_type']?.toString() ?? 'Veri yok',
      '100 km içindeki fay': raw['n_faults_within_100km']?.toString() ?? 'Veri yok',
    };
    return Column(children: fields.entries.map((entry) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Expanded(child: Text(entry.key, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
        Expanded(child: Text(entry.value, textAlign: TextAlign.end, style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600))),
      ]),
    )).toList());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.terrain),
            const SizedBox(width: 8),
            Expanded(child: Text('Fay ve segment bağlamı', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
            TextButton(onPressed: _loading ? null : _load, child: Text(_loading ? 'Yükleniyor' : 'Fay bilgisini getir')),
          ]),
          if (_fault != null) ...[
            finalFeatures(_fault!['features']),
            const SizedBox(height: 8),
            ...((_fault!['nearest_faults'] as List?) ?? const []).take(3).map((item) {
              final fault = item is Map ? item : const {};
              final name = fault['name']?.toString() ?? 'İsimsiz segment';
              final distance = fault['distance_km'];
              final type = fault['slip_type']?.toString() ?? 'Bilinmiyor';
              final catalog = fault['catalog_name']?.toString() ?? 'GEM kaynak derlemesi';
              final slipRate = fault['slip_rate'];
              final quality = fault['epistemic_quality']?.toString();
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.route_outlined),
                title: Text(name),
                subtitle: Text(
                  '$catalog · $type · Mesafe: ${distance ?? 'Bilinmiyor'} km'
                  ' · Kayma hızı: ${slipRate ?? 'Veri yok'} mm/yıl'
                  '${quality == null ? '' : ' · Epistemik kalite: $quality'}',
                ),
              );
            }),
          ] else if (_error != null) ...[
            Text('Fay verisi alınamadı: $_error', style: TextStyle(color: theme.colorScheme.error)),
          ] else ...[
            Text('En yakın fay bilgisi mevcut backend uç noktasından sorgulanır. Bu panel, harita üzerinde doğrulanmamış fay geometrisi çizmez.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ]),
      ),
    );
  }
}

/// Reusable section title for the analysis workspace.
class AnalysisSectionHeader extends StatelessWidget {
  final String index;
  final String title;
  final String subtitle;
  const AnalysisSectionHeader({super.key, required this.index, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 30, height: 30, alignment: Alignment.center,
          decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(8)),
          child: Text(index, style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800, color: theme.colorScheme.onPrimaryContainer)),
        ),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ])),
      ]),
    );
  }
}

/// Data provenance and model identity. Registry fields are rendered as
/// supplied by the backend; missing hashes/timestamps remain explicitly absent.
class DataProvenancePanel extends StatefulWidget {
  final Map<String, dynamic> analysis;
  const DataProvenancePanel({super.key, required this.analysis});

  @override
  State<DataProvenancePanel> createState() => _DataProvenancePanelState();
}

class _DataProvenancePanelState extends State<DataProvenancePanel> {
  final ApiService _api = ApiService();
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _registry;

  Future<void> _loadRegistry() async {
    setState(() { _loading = true; _error = null; });
    try {
      final result = await _api.fetchModelRegistry();
      if (!mounted) return;
      setState(() { _registry = result; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dataset = (_registry?['dataset'] as Map?)?.cast<String, dynamic>() ?? {};
    final validation = (_registry?['validation_by_method'] as Map?)?.keys.toList() ?? [];
    final source = widget.analysis['source']?.toString() ?? 'Belirtilmemiş';
    final cache = widget.analysis['cache'];
    final eventCount = widget.analysis['n_events'];
    final version = _registry?['version']?.toString();
    final datasetHash = dataset['sha256']?.toString();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.verified_outlined),
            const SizedBox(width: 8),
            Expanded(child: Text('Veri kökeni ve model kimliği', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
            TextButton(onPressed: _loading ? null : _loadRegistry, child: Text(_loading ? 'Yükleniyor' : 'Model kaydını getir')),
          ]),
          _provenanceRow(context, 'Veri kaynağı', source),
          _provenanceRow(context, 'Önbellek', cache == null ? 'Bilinmiyor' : (cache == true ? 'Önbellekten' : 'Yeni sorgu')),
          _provenanceRow(context, 'Katalog olay sayısı', eventCount?.toString() ?? 'Belirtilmemiş'),
          if (_registry != null) ...[
            const Divider(height: 20),
            _provenanceRow(context, 'Model sürümü', version ?? 'Kayıt yok'),
            _provenanceRow(context, 'Veri kümesi SHA-256', datasetHash ?? 'Kayıtta bulunmuyor'),
            _provenanceRow(context, 'Doğrulama yöntemleri', validation.isEmpty ? 'Kayıt yok' : validation.join(', ')),
          ],
          if (_error != null) Text('Model kaydı alınamadı: $_error', style: TextStyle(color: theme.colorScheme.error)),
          if (_loading) const LinearProgressIndicator(),
          Text('Veri güncelliği, katalog kaynağının kendi zaman damgası döndürülüyorsa ayrıca raporlanır. Kaynakta bulunmayan tarih burada varsayılmaz.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ]),
      ),
    );
  }

  Widget _provenanceRow(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
        const SizedBox(width: 12),
        Expanded(child: Text(value, textAlign: TextAlign.end, style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

