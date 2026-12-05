import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../models/zone_model.dart';
import '../services/api_service.dart';
import '../theme/index.dart';
import '../widgets/index.dart';

class ZoneCompareScreen extends StatefulWidget {
  final List<ZoneModel> zones;
  final ZoneModel? initialZoneA;

  const ZoneCompareScreen({
    super.key,
    required this.zones,
    this.initialZoneA,
  });

  @override
  State<ZoneCompareScreen> createState() => _ZoneCompareScreenState();
}

class _ZoneCompareScreenState extends State<ZoneCompareScreen> {
  final ApiService _apiService = ApiService();

  ZoneModel? _zoneA;
  ZoneModel? _zoneB;

  Map<String, dynamic>? _dataA;
  Map<String, dynamic>? _dataB;

  bool _loading = false;
  String? _error;

  bool get _canCompare =>
      !_loading &&
      _zoneA?.lat != null &&
      _zoneA?.lon != null &&
      _zoneB?.lat != null &&
      _zoneB?.lon != null;

  @override
  void initState() {
    super.initState();
    _zoneA = widget.initialZoneA;
  }

  Future<void> _compare() async {
    final latA = _zoneA?.lat;
    final lonA = _zoneA?.lon;
    final latB = _zoneB?.lat;
    final lonB = _zoneB?.lon;

    if (latA == null || lonA == null || latB == null || lonB == null) {
      setState(() {
        _error = 'Karşılaştırma için iki zone da geçerli koordinata sahip olmalı.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _dataA = null;
      _dataB = null;
    });

    try {
      final results = await Future.wait([
        _apiService.fetchDualRisk(lat: latA, lon: lonA),
        _apiService.fetchDualRisk(lat: latB, lon: lonB),
      ]);

      if (!mounted) return;

      setState(() {
        _dataA = results[0];
        _dataB = results[1];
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

  Future<void> _downloadPdf() async {
    final latA = _zoneA?.lat;
    final lonA = _zoneA?.lon;
    final latB = _zoneB?.lat;
    final lonB = _zoneB?.lon;
    if (latA == null || lonA == null || latB == null || lonB == null) return;

    final url = '${AppConfig.baseUrl}/api/pdf/compare'
        '?lat_a=${latA.toStringAsFixed(4)}'
        '&lon_a=${lonA.toStringAsFixed(4)}'
        '&lat_b=${latB.toStringAsFixed(4)}'
        '&lon_b=${lonB.toStringAsFixed(4)}';

    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _swap() {
    setState(() {
      final tmpZone = _zoneA;
      _zoneA = _zoneB;
      _zoneB = tmpZone;

      final tmpData = _dataA;
      _dataA = _dataB;
      _dataB = tmpData;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isWide = MediaQuery.of(context).size.width > 800;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Zone Karşılaştırma'),
        actions: [
          if (_dataA != null && _dataB != null) ...[
            IconButton(
              icon: const Icon(Icons.picture_as_pdf_outlined),
              tooltip: 'PDF İndir',
              onPressed: _downloadPdf,
            ),
            IconButton(
              icon: const Icon(Icons.refresh_outlined),
              tooltip: 'Yenile',
              onPressed: _compare,
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          _buildSelectorRow(context),
          if (_loading)
            LinearProgressIndicator(
              color: theme.colorScheme.primary,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          if (_error != null) _buildError(context),
          if (_dataA != null && _dataB != null)
            Expanded(child: _buildCompareBody(context, isWide)),
          if (!_loading && _dataA == null && _error == null)
            Expanded(child: _buildEmptyState(context)),
        ],
      ),
    );
  }

  Widget _buildSelectorRow(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: theme.colorScheme.surfaceContainerHigh,
      padding: const EdgeInsets.all(AppTheme.spaceMD),
      child: Row(
        children: [
          Expanded(
            child: _buildDropdown(
              context,
              _zoneA,
              'Zone A',
              (z) => setState(() => _zoneA = z),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.swap_horiz_outlined),
            tooltip: 'Yer değiştir',
            onPressed: _swap,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          Expanded(
            child: _buildDropdown(
              context,
              _zoneB,
              'Zone B',
              (z) => setState(() => _zoneB = z),
            ),
          ),
          const SizedBox(width: AppTheme.spaceSM),
          ElevatedButton.icon(
            onPressed: _canCompare ? _compare : null,
            icon: const Icon(Icons.compare_arrows_outlined, size: 16),
            label: const Text('Karşılaştır'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spaceLG,
                vertical: AppTheme.spaceMD,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdown(
    BuildContext context,
    ZoneModel? value,
    String hint,
    ValueChanged<ZoneModel?> onChanged,
  ) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceMD,
        vertical: AppTheme.spaceXS,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: DropdownButton<ZoneModel>(
        value: value,
        hint: Text(
          hint,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        isExpanded: true,
        underline: const SizedBox.shrink(),
        dropdownColor: theme.colorScheme.surfaceContainerHigh,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurface,
        ),
        items: widget.zones.map((z) {
          return DropdownMenuItem(
            value: z,
            child: Text(z.displayName, overflow: TextOverflow.ellipsis),
          );
        }).toList(),
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildCompareBody(BuildContext context, bool isWide) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.all(isWide ? AppTheme.spaceLG : AppTheme.spaceMD),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDeltaSummary(context),
          const SizedBox(height: AppTheme.spaceLG),
          _buildZoneHeaders(context),
          const SizedBox(height: AppTheme.spaceMD),
          ..._buildSections(context),
        ],
      ),
    );
  }

  Widget _buildDeltaSummary(BuildContext context) {
    final theme = Theme.of(context);
    final scoreA = ((_dataA!['combined'] as Map<String, dynamic>?)?['score'] as num?)?.toDouble() ?? 0.0;
    final scoreB = ((_dataB!['combined'] as Map<String, dynamic>?)?['score'] as num?)?.toDouble() ?? 0.0;
    final delta = (scoreA - scoreB).abs();
    final higher = scoreA > scoreB ? _zoneA! : _zoneB!;
    final higherColor = scoreA > scoreB ? AppTheme.infoBlue : AppTheme.warningAmber;
    final tie = delta < 0.005;

    return Card(
      child: Container(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: tie
                ? [
                    theme.colorScheme.surfaceContainerHighest,
                    theme.colorScheme.surfaceContainerHigh,
                  ]
                : [
                    higherColor.withValues(alpha: 0.15),
                    higherColor.withValues(alpha: 0.05),
                  ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(AppTheme.radiusLG),
          border: Border.all(
            color: (tie
                    ? theme.colorScheme.outlineVariant
                    : higherColor.withValues(alpha: 0.4)),
          ),
        ),
        child: Row(
          children: [
            Icon(
              tie ? Icons.balance_outlined : Icons.warning_amber_rounded,
              color: tie ? theme.colorScheme.onSurfaceVariant : higherColor,
              size: 32,
            ),
            const SizedBox(width: AppTheme.spaceMD),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tie
                        ? 'İki zone benzer risk seviyesinde'
                        : 'Daha yüksek risk: ${higher.displayName}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: AppTheme.spaceXS),
                  Text(
                    tie
                        ? 'Fark: sadece ${(delta * 100).toStringAsFixed(1)} puan'
                        : 'Risk farkı: ${(delta * 100).toStringAsFixed(1)} puan',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (!tie)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.spaceMD,
                  vertical: AppTheme.spaceXS,
                ),
                decoration: BoxDecoration(
                  color: higherColor,
                  borderRadius: BorderRadius.circular(AppTheme.radiusXL),
                ),
                child: Text(
                  '+${(delta * 100).toStringAsFixed(1)}%',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildZoneHeaders(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        SizedBox(
          width: 140,
          child: Text(
            'Zone',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: _buildZoneHeaderCard(
            context,
            _zoneA!,
            _dataA!,
            AppTheme.infoBlue,
            'A',
          ),
        ),
        const SizedBox(width: AppTheme.spaceSM),
        Expanded(
          child: _buildZoneHeaderCard(
            context,
            _zoneB!,
            _dataB!,
            AppTheme.warningAmber,
            'B',
          ),
        ),
      ],
    );
  }

  Widget _buildZoneHeaderCard(
    BuildContext context,
    ZoneModel zone,
    Map<String, dynamic> data,
    Color accent,
    String tag,
  ) {
    final theme = Theme.of(context);
    final combined = data['combined'] as Map<String, dynamic>? ?? {};
    final score = (combined['score'] as num?)?.toDouble() ?? 0.0;
    final level = combined['level'] as String? ?? '-';
    final riskLevel = _parseRiskLevel(level);
    final color = _riskColor(riskLevel);

    return Card(
      child: Container(
        padding: const EdgeInsets.all(AppTheme.spaceMD),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radiusMD),
          border: Border(
            left: BorderSide(color: accent, width: 4),
            top: BorderSide(color: color.withValues(alpha: 0.4)),
            right: BorderSide(color: color.withValues(alpha: 0.4)),
            bottom: BorderSide(color: color.withValues(alpha: 0.4)),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spaceSM,
                    vertical: AppTheme.spaceXS,
                  ),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSM),
                  ),
                  child: Text(
                    tag,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: AppTheme.spaceSM),
                Expanded(
                  child: Text(
                    zone.displayName,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceSM),
            Row(
              children: [
                RiskBadge(
                  level: riskLevel,
                  size: RiskBadgeSize.small,
                  showLabel: true,
                ),
                const SizedBox(width: AppTheme.spaceSM),
                Text(
                  '${(score * 100).toStringAsFixed(1)}%',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildSections(BuildContext context) {
    return [
      _buildSection(context, 'Nihai Operasyonel Risk', _extractFinalRisk),
      _buildSection(context, 'Uzun Vadeli Segment Riski', _extractLongTerm),
      _buildSection(context, 'Kısa Vadeli Anomali', _extractShortTerm),
      _buildSection(context, 'Poisson Hazard', _extractHazard),
      _buildSection(context, 'En Yakın Fay', _extractFault),
      _buildSection(context, 'GPS Deformasyon', _extractGps),
      _buildSection(context, 'Tarihsel Öncüller', _extractPrecursors),
    ];
  }

  Widget _buildSection(
    BuildContext context,
    String title,
    Map<String, String> Function(Map<String, dynamic>) extractor,
  ) {
    final theme = Theme.of(context);
    final rowsA = extractor(_dataA!);
    final rowsB = extractor(_dataB!);
    final keys = rowsA.keys.toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spaceMD),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: AppTheme.spaceSM),
            child: Text(
              title,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Card(
            child: Column(
              children: keys.map((k) {
                final vA = rowsA[k] ?? '-';
                final vB = rowsB[k] ?? '-';
                final isFirst = k == keys.first;
                final isLast = k == keys.last;
                return _buildMetricRow(
                  context,
                  k,
                  vA,
                  vB,
                  isFirst: isFirst,
                  isLast: isLast,
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricRow(
    BuildContext context,
    String label,
    String vA,
    String vB, {
    bool isFirst = false,
    bool isLast = false,
  }) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: isLast
              ? BorderSide.none
              : BorderSide(
                  color: theme.colorScheme.outlineVariant,
                  width: 0.5,
                ),
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceMD,
        vertical: AppTheme.spaceSM,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              vA,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: AppTheme.spaceSM),
          Expanded(
            child: Text(
              vB,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Map<String, String> _extractFinalRisk(Map<String, dynamic> data) {
    final c = data['combined'] as Map<String, dynamic>? ?? {};
    final score = (c['score'] as num?)?.toDouble();
    final level = c['level'] as String? ?? '-';
    return {
      'Skor': score != null ? '${(score * 100).toStringAsFixed(1)}%' : '-',
      'Seviye': level,
    };
  }

  Map<String, String> _extractLongTerm(Map<String, dynamic> data) {
    final lt = data['long_term'] as Map<String, dynamic>? ?? {};
    final score = (lt['score'] as num?)?.toDouble();
    final level = lt['level'] as String? ?? '-';
    return {
      'Skor': score != null ? '${(score * 100).toStringAsFixed(1)}%' : '-',
      'Seviye': level,
    };
  }

  Map<String, String> _extractShortTerm(Map<String, dynamic> data) {
    final st = data['short_term'] as Map<String, dynamic>? ?? {};
    final raw = (st['st_raw'] as num?)?.toDouble();
    final adj = (st['st_adjusted'] as num?)?.toDouble();
    final level = st['st_adjusted_level'] as String? ?? '-';
    return {
      'Ham Skor': raw != null ? '${(raw * 100).toStringAsFixed(1)}%' : '-',
      'Ayarlanmış': adj != null ? '${(adj * 100).toStringAsFixed(1)}%' : '-',
      'Seviye': level,
    };
  }

  Map<String, String> _extractHazard(Map<String, dynamic> data) {
    final h = data['horizons'] as Map<String, dynamic>? ?? {};
    String fmt(dynamic v) {
      if (v is num) return '${v.toStringAsFixed(2)}%';
      return '-';
    }
    return {
      '30 gün': fmt(h['30d']),
      '90 gün': fmt(h['90d']),
      '1 yıl': fmt(h['1y']),
      '5 yıl': fmt(h['5y']),
    };
  }

  Map<String, String> _extractFault(Map<String, dynamic> data) {
    final faultsBlock = data['faults'] as Map<String, dynamic>? ?? {};
    final nearest = faultsBlock['nearest_faults'] as List<dynamic>? ?? [];
    if (nearest.isEmpty) return {'Fay': 'Veri yok'};

    final f = nearest.first as Map<String, dynamic>;
    final name = f['name'] as String? ?? '-';
    final dist = (f['distance_km'] as num?)?.toDouble();
    final type = f['slip_type'] as String? ?? '-';
    final length = (f['length_km'] as num?)?.toDouble();

    return {
      'Ad': name.length > 28 ? '${name.substring(0, 26)}..' : name,
      'Mesafe': dist != null ? '${dist.toStringAsFixed(1)} km' : '-',
      'Tip': type,
      'Uzunluk': length != null ? '${length.toStringAsFixed(1)} km' : '-',
    };
  }

  Map<String, String> _extractGps(Map<String, dynamic> data) {
    final gps = data['gps'] as Map<String, dynamic>? ?? {};
    final stations = (gps['gps_n_stations'] as num?)?.toInt();
    final strain = (gps['gps_strain_rate'] as num?)?.toDouble();
    final meanVh = (gps['gps_mean_vh_mm_yr'] as num?)?.toDouble();

    return {
      'İstasyon': stations != null ? '$stations' : '-',
      'Ort. Hız': meanVh != null ? '${meanVh.toStringAsFixed(1)} mm/yr' : '-',
      'Strain Rate': strain != null
          ? '${strain.toStringAsExponential(2)} /yr'
          : '-',
    };
  }

  Map<String, String> _extractPrecursors(Map<String, dynamic> data) {
    final nlp = data['nlp'] as Map<String, dynamic>? ?? {};
    final summary = nlp['summary'] as Map<String, dynamic>? ?? {};
    final types = summary['precursor_types'] as List<dynamic>? ?? [];
    final nHist = (summary['n_historical'] as num?)?.toInt() ?? 0;

    if (types.isEmpty && nHist == 0) return {'Öncüller': 'Veri yok'};

    final typeStr = types.take(4).map((e) => e.toString()).join(', ');

    return {
      'Tipler': typeStr.isEmpty ? '-' : typeStr,
      'Tarihsel': '$nHist olay',
    };
  }

  RiskLevel _parseRiskLevel(String level) {
    switch (level.toLowerCase()) {
      case 'kritik':
      case 'critical':
        return RiskLevel.critical;
      case 'yüksek':
      case 'high':
        return RiskLevel.high;
      case 'orta':
      case 'medium':
        return RiskLevel.medium;
      case 'dikkat':
      case 'attention':
        return RiskLevel.attention;
      case 'düşük':
      case 'low':
        return RiskLevel.low;
      default:
        return RiskLevel.unknown;
    }
  }

  Color _riskColor(RiskLevel level) {
    switch (level) {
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

  Widget _buildError(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.all(AppTheme.spaceMD),
      padding: const EdgeInsets.all(AppTheme.spaceMD),
      decoration: BoxDecoration(
        color: AppTheme.criticalRed.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        border: Border.all(color: AppTheme.criticalRed.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: AppTheme.criticalRed, size: 18),
          const SizedBox(width: AppTheme.spaceSM),
          Expanded(
            child: Text(
              _error ?? 'Bilinmeyen hata',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppTheme.criticalRed,
              ),
            ),
          ),
          TextButton(
            onPressed: _canCompare ? _compare : null,
            child: const Text('Tekrar'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Spacer(),
        Icon(
          Icons.compare_arrows_outlined,
          size: 64,
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.15),
        ),
        const SizedBox(height: AppTheme.spaceLG),
        Text(
          'İki zone seçin ve Karşılaştır\'a basın',
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
        ),
        const SizedBox(height: AppTheme.spaceLG),
        Text(
          'veya hızlı başlangıç:',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
        ),
        const SizedBox(height: AppTheme.spaceMD),
        _buildPresets(context),
        const Spacer(),
      ],
    );
  }

  Widget _buildPresets(BuildContext context) {
    final theme = Theme.of(context);
    final presets = <Map<String, String>>[
      {'a': 'marmara', 'b': 'cascadia', 'label': 'Marmara vs Cascadia'},
      {'a': 'lima', 'b': 'valparaiso', 'label': 'Lima vs Valparaiso'},
      {'a': 'marmara', 'b': 'san_andreas', 'label': 'Marmara vs San Andreas'},
      {'a': 'manila', 'b': 'cascadia', 'label': 'Manila vs Cascadia'},
    ];

    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceMD),
        itemCount: presets.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppTheme.spaceSM),
        itemBuilder: (context, i) {
          final p = presets[i];
          return ActionChip(
            avatar: Icon(Icons.flash_on, size: 14, color: AppTheme.warningAmber),
            label: Text(
              p['label']!,
              style: theme.textTheme.labelSmall,
            ),
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            side: BorderSide(
              color: theme.colorScheme.outlineVariant,
            ),
            onPressed: () => _applyPreset(p['a']!, p['b']!),
          );
        },
      ),
    );
  }

  void _applyPreset(String keyA, String keyB) {
    ZoneModel? findByKey(String key) {
      for (final z in widget.zones) {
        if (z.id.toLowerCase() == key.toLowerCase()) return z;
      }
      return null;
    }

    final za = findByKey(keyA);
    final zb = findByKey(keyB);
    if (za == null || zb == null) return;

    setState(() {
      _zoneA = za;
      _zoneB = zb;
    });
    _compare();
  }
}