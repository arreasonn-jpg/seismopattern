import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../services/api_service.dart';
import '../services/analysis_history_service.dart';
import '../theme/index.dart';
import '../widgets/index.dart';
import '../widgets/analysis_insights.dart';

class AnalyzeScreen extends StatefulWidget {
  const AnalyzeScreen({super.key});

  @override
  State<AnalyzeScreen> createState() => _AnalyzeScreenState();
}

class _AnalyzeScreenState extends State<AnalyzeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _latController = TextEditingController(text: '40.77');
  DateTime? _omoriRefDate;
  bool _omoriRequested = false;
  final _lonController = TextEditingController(text: '29.00');
  final _apiService = ApiService();
  final _historyService = AnalysisHistoryService();
  List<AnalysisHistoryItem> _history = [];

  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _result;
  double? _lastLat;
  double? _lastLon;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final list = await _historyService.getAll();
    if (mounted) {
      setState(() {
        _history = list;
      });
    }
  }

  Future<void> _clearHistory() async {
    await _historyService.clear();
    if (mounted) {
      setState(() {
        _history = [];
      });
    }
  }

  void _useHistoryItem(AnalysisHistoryItem item) {
    _latController.text = item.lat.toString();
    _lonController.text = item.lon.toString();
    setState(() {});
    _analyze();
  }

  @override
  void dispose() {
    _latController.dispose();
    _lonController.dispose();
    super.dispose();
  }

  Future<void> _analyze() async {
    if (!_formKey.currentState!.validate()) return;

    final lat = double.parse(_latController.text.trim());
    final lon = double.parse(_lonController.text.trim());

    setState(() {
      _loading = true;
      _error = null;
      _result = null;
      _lastLat = lat;
      _lastLon = lon;
    });

    try {
      final data = await _apiService.fetchUncertainty(lat: lat, lon: lon);
      setState(() {
        _result = data;
        _loading = false;
      });
      await _historyService.add(lat: lat, lon: lon);
      await _loadHistory();
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _usePreset(String label, double lat, double lon) {
    _latController.text = lat.toString();
    _lonController.text = lon.toString();
    setState(() {});
  }

  String? _validateLat(String? v) {
    if (v == null || v.trim().isEmpty) return 'Enlem gerekli';
    final d = double.tryParse(v.trim());
    if (d == null) return 'Sayı olmalı';
    if (d < -90 || d > 90) return '-90 ile 90 arası';
    return null;
  }

  String? _validateLon(String? v) {
    if (v == null || v.trim().isEmpty) return 'Boylam gerekli';
    final d = double.tryParse(v.trim());
    if (d == null) return 'Sayı olmalı';
    if (d < -180 || d > 180) return '-180 ile 180 arası';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppTheme.spaceMD),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.spaceLG),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Analiz Merkezi',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppTheme.spaceXS),
                Text(
                  'Konum seçin, katalog davranışını inceleyin ve model çıktılarının belirsizliğini değerlendirin.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppTheme.spaceLG),
                Form(
                  key: _formKey,
                  child: ResponsiveGridView(
                    minItemWidth: 180,
                    maxItemWidth: 300,
                    spacing: AppTheme.spaceMD,
                    children: [
                      TextFormField(
                        controller: _latController,
                        decoration: InputDecoration(
                          labelText: 'Enlem (Lat)',
                          hintText: '40.77',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                          ),
                          prefixIcon: Icon(Icons.location_on_outlined, color: theme.colorScheme.primary),
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[0-9\.\-]'),
                          ),
                        ],
                        validator: _validateLat,
                      ),
                      TextFormField(
                        controller: _lonController,
                        decoration: InputDecoration(
                          labelText: 'Boylam (Lon)',
                          hintText: '29.00',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                          ),
                          prefixIcon: Icon(Icons.location_on_outlined, color: theme.colorScheme.primary),
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[0-9\.\-]'),
                          ),
                        ],
                        validator: _validateLon,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTheme.spaceSM),
                OutlinedButton.icon(
                  onPressed: _loading ? null : () async {
                    final picked = await AnalysisMapPicker.show(
                      context,
                      initialLat: double.tryParse(_latController.text) ?? 39.0,
                      initialLon: double.tryParse(_lonController.text) ?? 35.0,
                    );
                    if (picked != null && mounted) {
                      setState(() {
                        _latController.text = picked.latitude.toStringAsFixed(5);
                        _lonController.text = picked.longitude.toStringAsFixed(5);
                      });
                    }
                  },
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Haritadan koordinat seç'),
                ),
                const SizedBox(height: AppTheme.spaceMD),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _loading ? null : _analyze,
                    icon: _loading
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: theme.colorScheme.onPrimary,
                            ),
                          )
                        : Icon(Icons.analytics_outlined),
                    label: Text(_loading ? 'Hesaplanıyor...' : 'Analiz Et'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceMD),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppTheme.spaceMD),
        if (_history.isNotEmpty) ...[
          _HistoryChips(
            items: _history,
            onTap: _useHistoryItem,
            onClear: _clearHistory,
          ),
          const SizedBox(height: AppTheme.spaceMD),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.spaceMD),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hızlı Örnekler',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppTheme.spaceSM),
                Wrap(
                  spacing: AppTheme.spaceSM,
                  runSpacing: AppTheme.spaceSM,
                  children: [
                    _preset('İstanbul', 41.01, 28.98),
                    _preset('Tokyo', 35.68, 139.69),
                    _preset('San Francisco', 37.77, -122.42),
                    _preset('Los Angeles', 34.05, -118.24),
                    _preset('Lima', -12.05, -77.04),
                    _preset('Katmandu', 27.72, 85.32),
                    _preset('Santiago', -33.45, -70.66),
                    _preset('Anchorage', 61.22, -149.90),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppTheme.spaceMD),
        if (_error != null)
          Card(
            color: AppTheme.errorRed.withValues(alpha: 0.1),
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spaceMD),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: AppTheme.errorRed, size: 20),
                  const SizedBox(width: AppTheme.spaceSM),
                  Expanded(
                    child: Text(
                      _error!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppTheme.errorRed,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_result != null) _buildResult(_result!),
        const SizedBox(height: AppTheme.spaceLG),
        Card(
          color: AppTheme.warningAmber.withValues(alpha: 0.1),
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.spaceMD),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: AppTheme.warningAmber, size: 20),
                const SizedBox(width: AppTheme.spaceSM),
                Expanded(
                  child: Text(
                    'Skorlar araştırma amaçlı olasılıksal göstergelerdir. '
                    'Deterministik deprem tahmini değildir.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _preset(String label, double lat, double lon) {
    final theme = Theme.of(context);
    return ActionChip(
      label: Text(label),
      onPressed: () => _usePreset(label, lat, lon),
      avatar: Icon(Icons.location_on_outlined, size: 16, color: theme.colorScheme.primary),
      backgroundColor: theme.colorScheme.surfaceContainerHighest,
      side: BorderSide(color: theme.colorScheme.outlineVariant),
    );
  }

  Widget _buildResult(Map<String, dynamic> data) {
    final theme = Theme.of(context);
    if (data['error'] != null) {
      return Card(
        color: AppTheme.warningAmber.withValues(alpha: 0.1),
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spaceMD),
          child: Text(
            data['error'].toString(),
            style: TextStyle(color: AppTheme.warningAmber),
          ),
        ),
      );
    }

    final mean = (data['mean'] as num?)?.toDouble();
    final std = (data['std'] as num?)?.toDouble();
    final ciLower = (data['ci_lower'] as num?)?.toDouble();
    final ciUpper = (data['ci_upper'] as num?)?.toDouble();
    final nModels = data['n_models'];
    final patternType = data['pattern_type']?.toString() ?? '-';
    final nEvents = data['n_events'];


    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.analytics_outlined, color: theme.colorScheme.primary, size: 26),
                const SizedBox(width: AppTheme.spaceSM),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Bootstrap belirsizlik çıktısı', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      Text(
                        '${_lastLat?.toStringAsFixed(4)}, ${_lastLon?.toStringAsFixed(4)}',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Bu skor modelin ürettiği örüntü/anomali göstergesidir. Tek başına deprem olasılığı, tehlike seviyesi veya model güvenilirliği değildir.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppTheme.spaceLG),
            if (_lastLat != null && _lastLon != null) ...[
              AnalysisSectionHeader(
                index: '01',
                title: 'Zamansal sismik davranış',
                subtitle: 'Katalogdan türetilen pencere özellikleri ve b-değeri',
              ),
              HistoricalFeaturePanel(
                key: ValueKey('history-${_lastLat}-${_lastLon}'),
                lat: _lastLat!,
                lon: _lastLon!,
              ),
              const SizedBox(height: AppTheme.spaceMD),
              AnalysisSectionHeader(
                index: '01B',
                title: 'Ham deprem kataloğu',
                subtitle: 'USGS ComCat gözlemleri: büyüklük-zaman, aylık oran ve kümülatif sayı',
              ),
              SeismicCatalogPanel(
                key: ValueKey('catalog-${_lastLat}-${_lastLon}'),
                lat: _lastLat!,
                lon: _lastLon!,
              ),
              const SizedBox(height: AppTheme.spaceMD),
              AnalysisSectionHeader(
                index: '02',
                title: 'Mekânsal ve fay bağlamı',
                subtitle: 'Koordinat çevresindeki mevcut fay veritabanı sorgusu',
              ),
              FaultContextPanel(
                key: ValueKey('fault-${_lastLat}-${_lastLon}'),
                lat: _lastLat!,
                lon: _lastLon!,
              ),
              const SizedBox(height: AppTheme.spaceMD),
              DataProvenancePanel(
                key: ValueKey('provenance-${_lastLat}-${_lastLon}'),
                analysis: data,
              ),
              const SizedBox(height: AppTheme.spaceMD),
              AnalysisSectionHeader(
                index: '03',
                title: 'Uzun vadeli segment tehlikesi ve kısa vadeli model',
                subtitle: 'Birbirinden ayrı değerlendirilmesi gereken çıktılar',
              ),
              DualRiskPanel(
                key: ValueKey(
                  'dr-analyze-${_lastLat!.toStringAsFixed(4)}-${_lastLon!.toStringAsFixed(4)}',
                ),
                lat: _lastLat!,
                lon: _lastLon!,
              ),
              const SizedBox(height: AppTheme.spaceLG),
              PdfDownloadButton(
                key: ValueKey(
                  'pdf-${_lastLat!.toStringAsFixed(4)}-${_lastLon!.toStringAsFixed(4)}',
                ),
                lat: _lastLat!,
                lon: _lastLon!,
                autoStart: false,
              ),
              const SizedBox(height: AppTheme.spaceMD),
              _buildOmoriSection(),
              const SizedBox(height: AppTheme.spaceSM),
              _buildDebiasedSection(),
              const SizedBox(height: AppTheme.spaceSM),
              _buildShapSection(),
              const SizedBox(height: AppTheme.spaceMD),
              const ScientificLiteraturePanel(),
            ],
            const SizedBox(height: AppTheme.spaceMD),
            ExpansionTile(
              title: Text(
                'Bootstrap Belirsizlik Detayı',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Mean: ${mean?.toStringAsFixed(3) ?? '—'} | Std: ${std?.toStringAsFixed(3) ?? '—'}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.symmetric(vertical: AppTheme.spaceSM),
              children: [
                Text(
                  'Mean (ortalama skor)',
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: AppTheme.spaceXS),
                if (mean != null) _buildProgressBar(mean, theme.colorScheme.primary),
                const SizedBox(height: AppTheme.spaceXS),
                Text(
                  mean?.toStringAsFixed(4) ?? 'Veri yok',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppTheme.spaceMD),
                ResponsiveGridView(
                  minItemWidth: 120,
                  spacing: AppTheme.spaceMD,
                  children: [
                    _buildStatCard('Std', std?.toStringAsFixed(4) ?? '—'),
                    _buildStatCard(
                      'CI [%95]',
                      ciLower == null || ciUpper == null ? '—' : '${ciLower.toStringAsFixed(3)} - ${ciUpper.toStringAsFixed(3)}',
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.spaceSM),
                ResponsiveGridView(
                  minItemWidth: 120,
                  spacing: AppTheme.spaceMD,
                  children: [
                    _buildStatCard('Model sayısı', nModels?.toString() ?? '-'),
                    _buildStatCard('Pattern', patternType),
                    _buildStatCard('Olay sayısı', nEvents?.toString() ?? '-'),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceSM),
            ExpansionTile(
              title: Text(
                'Raw JSON',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppTheme.spaceMD),
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: SelectableText(
                    const JsonEncoder.withIndent('  ').convert(data),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressBar(double value, Color color) {
    final clamped = value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.radiusSM),
      child: LinearProgressIndicator(
        value: clamped,
        minHeight: 10,
        backgroundColor: color.withValues(alpha: 0.15),
        valueColor: AlwaysStoppedAnimation<Color>(color),
        borderRadius: BorderRadius.circular(AppTheme.radiusSM),
      ),
    );
  }

  Widget _buildStatCard(String label, String value) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceSM),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppTheme.radiusSM),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppTheme.spaceXXS),
          Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOmoriSection() {
    final theme = Theme.of(context);
    final lat = _lastLat;
    final lon = _lastLon;
    if (lat == null || lon == null) return const SizedBox.shrink();

    final refDateStr = _omoriRefDate != null
        ? '${_omoriRefDate!.year}-${_omoriRefDate!.month.toString().padLeft(2, '0')}-${_omoriRefDate!.day.toString().padLeft(2, '0')}'
        : null;

    return Card(
      child: ExpansionTile(
        leading: Icon(Icons.waves_outlined, color: AppTheme.highOrange, size: 22),
        title: Text(
          'Artçı Sonumleme (Omori-Utsu)',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          _omoriRequested && refDateStr != null
              ? 'Referans: $refDateStr'
              : 'Ana şok tarihini seçin (opsiyonel)',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        tilePadding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceMD),
        childrenPadding: const EdgeInsets.fromLTRB(
          AppTheme.spaceMD,
          0,
          AppTheme.spaceMD,
          AppTheme.spaceMD,
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: Icon(Icons.calendar_today_outlined, size: 16),
                  label: Text(
                    refDateStr ?? 'Ana şok tarihi seç',
                    style: theme.textTheme.labelLarge,
                  ),
                  onPressed: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _omoriRefDate ?? now.subtract(const Duration(days: 30)),
                      firstDate: DateTime(1900),
                      lastDate: now,
                      helpText: 'Ana şok (mainshock) tarihi',
                    );
                    if (picked != null) {
                      setState(() {
                        _omoriRefDate = picked;
                        _omoriRequested = true;
                      });
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.spaceMD,
                      vertical: AppTheme.spaceSM,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppTheme.spaceSM),
              if (_omoriRefDate != null)
                IconButton(
                  icon: Icon(Icons.clear, size: 18),
                  tooltip: 'Tarihi temizle',
                  onPressed: () {
                    setState(() {
                      _omoriRefDate = null;
                      _omoriRequested = false;
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: AppTheme.spaceMD),
          if (_omoriRequested)
            OmoriPanel(
              key: ValueKey('omori-analyze-${lat.toStringAsFixed(4)}-${lon.toStringAsFixed(4)}-${refDateStr ?? "auto"}'),
              lat: lat,
              lon: lon,
              refDate: refDateStr,
            )
          else
            Container(
              padding: const EdgeInsets.all(AppTheme.spaceMD),
              decoration: BoxDecoration(
                color: AppTheme.primaryBlue.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                border: Border.all(color: AppTheme.primaryBlue.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 18, color: AppTheme.primaryBlue),
                  const SizedBox(width: AppTheme.spaceSM),
                  Expanded(
                    child: Text(
                      'Artçı sonumleme analizi için bir ana şok tarihi seçin. '
                      'Model 30 günlük pencerede artçı depremleri fit eder.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDebiasedSection() {
    final theme = Theme.of(context);
    final lat = _lastLat;
    final lon = _lastLon;
    if (lat == null || lon == null) return const SizedBox.shrink();

    final mainScore = (_result?['mean'] as num?)?.toDouble();

    return Card(
      child: ExpansionTile(
        leading: Icon(Icons.tune_outlined, color: AppTheme.accentPurple, size: 22),
        title: Text(
          'Debiased Skor (bölge imzası azaltılmış)',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'Magnitude özellikleri çıkarılmış alternatif model',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        tilePadding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceMD),
        childrenPadding: EdgeInsets.zero,
        children: [
          DebiasedPanel(
            key: ValueKey('deb-${lat.toStringAsFixed(4)}-${lon.toStringAsFixed(4)}'),
            lat: lat,
            lon: lon,
            mainScore: mainScore,
          ),
        ],
      ),
    );
  }

  Widget _buildShapSection() {
    final theme = Theme.of(context);
    return Card(
      child: ExpansionTile(
        leading: Icon(Icons.insights_outlined, color: AppTheme.infoBlue, size: 22),
        title: Text(
          'Model Açıklaması (SHAP)',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'Modelin en çok ağırlık verdiği özellikler',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        tilePadding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceMD),
        childrenPadding: EdgeInsets.zero,
        children: [
          const ShapPanel(),
        ],
      ),
    );
  }
}


class _HistoryChips extends StatelessWidget {
  final List<AnalysisHistoryItem> items;
  final void Function(AnalysisHistoryItem) onTap;
  final VoidCallback onClear;

  const _HistoryChips({
    required this.items,
    required this.onTap,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceMD),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.history_outlined, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: AppTheme.spaceXS),
                Expanded(
                  child: Text(
                    'Son analizler',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onClear,
                  icon: Icon(Icons.delete_outline, size: 16),
                  label: Text(
                    'Temizle',
                    style: theme.textTheme.labelMedium,
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceSM),
                    minimumSize: const Size(0, 32),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceSM),
            Wrap(
              spacing: AppTheme.spaceSM,
              runSpacing: AppTheme.spaceSM,
              children: items.map((item) {
                return ActionChip(
                  avatar: Icon(Icons.location_on_outlined, size: 14, color: theme.colorScheme.primary),
                  label: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.displayLabel,
                        style: theme.textTheme.labelMedium,
                      ),
                      Text(
                        item.timeAgo,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  onPressed: () => onTap(item),
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
