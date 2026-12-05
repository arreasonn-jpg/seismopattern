import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/zone_model.dart';
import '../providers/app_provider.dart';
import '../services/usgs_service.dart';
import '../theme/index.dart';
import '../widgets/index.dart';
import 'zone_detail_screen.dart';
import 'zone_compare_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, app, _) {
        final loading = (app.isLoadingStatus && app.status == null) ||
            (app.isLoadingZones && app.zones.isEmpty);

        if (loading) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('Backend uyanıyor...'),
                SizedBox(height: 4),
                Text(
                  'İlk yükleme 30 saniye kadar sürebilir',
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            await Future.wait([app.loadStatus(), app.loadZones()]);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppTheme.spaceMD),
            children: [
              _HeroBanner(status: app.status),
              const SizedBox(height: AppTheme.spaceMD),
              _StatusBadge(
                status: app.status,
                hasError: app.statusError != null,
                errorMessage: app.statusError,
                onRetry: app.loadStatus,
              ),
              const SizedBox(height: AppTheme.spaceMD),
              _StatCards(
                status: app.status,
                zones: app.zones,
                modelRegistry: app.modelRegistry,
                modelMetrics: app.modelMetrics,
              ),
              const SizedBox(height: AppTheme.spaceMD),
              _CriticalZones(zones: app.zones),
              const SizedBox(height: AppTheme.spaceMD),
              _TopCompareCard(zones: app.zones),
              const SizedBox(height: AppTheme.spaceMD),
              _LiveQuakesSummary(onGoLive: () => app.goToLiveTab()),
              const SizedBox(height: AppTheme.spaceMD),
              const _DisclaimerCard(),
              const SizedBox(height: AppTheme.spaceMD),
              if (app.status != null) _RawJsonExpander(status: app.status!),
            ],
          ),
        );
      },
    );
  }
}

class _HeroBanner extends StatelessWidget {
  final Map<String, dynamic>? status;
  const _HeroBanner({required this.status});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final version = status?['version']?.toString() ?? '4.0';
    return Card(
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppTheme.spaceSM),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                  ),
                  child: Icon(
                    Icons.waves_outlined,
                    color: theme.colorScheme.onPrimary,
                    size: 28,
                  ),
                ),
                const SizedBox(width: AppTheme.spaceMD),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SeismoPattern',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        'v$version - Kalibre olasılıksal risk izleme',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final Map<String, dynamic>? status;
  final bool hasError;
  final String? errorMessage;
  final Future<void> Function() onRetry;

  const _StatusBadge({
    required this.status,
    required this.hasError,
    required this.errorMessage,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ok = status != null && !hasError;
    final color = ok ? AppTheme.successGreen : AppTheme.errorRed;
    final label = ok ? 'Backend online' : 'Backend offline';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceMD),
        child: Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.5),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppTheme.spaceSM),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    AppConfig.baseUrl,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (hasError && errorMessage != null)
                    Text(
                      errorMessage!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppTheme.errorRed,
                      ),
                    ),
                ],
              ),
            ),
            if (hasError)
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: () => onRetry(),
                tooltip: 'Yeniden dene',
              ),
          ],
        ),
      ),
    );
  }
}

class _StatCards extends StatelessWidget {
  final Map<String, dynamic>? status;
  final List<ZoneModel> zones;
  final Map<String, dynamic>? modelRegistry;
  final Map<String, dynamic>? modelMetrics;

  const _StatCards({
    required this.status,
    required this.zones,
    this.modelRegistry,
    this.modelMetrics,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final zoneCount = zones.length;
    final critical = zones.where((z) => z.riskLevelDisplay == 'KRITIK').length;
    final high = zones.where((z) => z.riskLevelDisplay == 'YÜKSEK').length;
    final medium = zones.where((z) => z.riskLevelDisplay == 'ORTA').length;

    // Extract contextualized metrics
    String primaryMetricLabel = 'Model AUC';
    String primaryMetricValue = '-';
    String metricContext = '';
    String? warningText;

    if (modelMetrics != null && modelMetrics!['metrics'] is List) {
      final metrics = modelMetrics!['metrics'] as List;
      if (metrics.isNotEmpty) {
        final firstMetric = metrics[0] as Map<String, dynamic>;
        primaryMetricLabel = firstMetric['metric']?.toString() ?? 'Model AUC';
        primaryMetricValue = firstMetric['value']?.toString() ?? '-';
        final method = modelMetrics!['validation_method']?.toString() ?? '';
        if (method.isNotEmpty && method != 'all') {
          metricContext = ' ($method)';
        }
        warningText = modelMetrics!['warning']?.toString();
      }
    } else if (status != null && status!['auc'] != null) {
      // Fallback to legacy hardcoded AUC
      primaryMetricValue = status!['auc'].toString();
      metricContext = ' (legacy)';
    }

    return Column(
      children: [
        ResponsiveGridView(
          children: [
            StatCard.metric(
              label: 'İzlenen Bölge',
              value: zoneCount.toString(),
              subtitle: 'Toplam sismik bölge',
              icon: Icons.public_outlined,
              customColor: AppTheme.primaryBlue,
            ),
            StatCard.risk(
              label: 'Kritik segment',
              value: critical.toString(),
              riskLevel: RiskLevel.critical,
              subtitle: 'Göreli model önceliği',
              icon: Icons.warning_amber_rounded,
            ),
            StatCard.risk(
              label: 'Yüksek öncelik',
              value: high.toString(),
              riskLevel: RiskLevel.high,
              subtitle: 'Göreli model önceliği',
              icon: Icons.trending_up,
            ),
            StatCard.risk(
              label: 'Orta öncelik',
              value: medium.toString(),
              riskLevel: RiskLevel.medium,
              subtitle: 'Göreli model önceliği',
              icon: Icons.remove_circle_outline,
            ),
            MetricCard.validated(
              title: primaryMetricLabel,
              value: primaryMetricValue,
              validationMethod: modelMetrics?['validation_method']?.toString() ?? '5-fold CV',
              dataset: modelRegistry?['dataset']?.toString(),
              modelVersion: modelRegistry?['model_version']?.toString(),
              icon: Icons.analytics_outlined,
              color: AppTheme.accentPurple,
              showWarning: warningText != null,
              warningText: warningText,
              variant: MetricCardVariant.compact,
            ),
          ],
          minItemWidth: 160,
          maxItemWidth: 280,
          childAspectRatio: 1.1,
          spacing: AppTheme.spaceMD,
        ),
      ],
    );
  }
}

class _CriticalZones extends StatelessWidget {
  final List<ZoneModel> zones;
  const _CriticalZones({required this.zones});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sorted = List<ZoneModel>.from(zones)
      ..sort((a, b) => b.riskSortKey.compareTo(a.riskSortKey));
    final top = sorted.take(5).toList();

    if (top.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceMD),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.local_fire_department, color: AppTheme.errorRed, size: 20),
                const SizedBox(width: AppTheme.spaceSM),
                Text(
                  'En yüksek riskli 5 bölge',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceSM),
            ...top.map((zone) => _ZoneRow(zone: zone)),
          ],
        ),
      ),
    );
  }
}

class _ZoneRow extends StatelessWidget {
  final ZoneModel zone;
  const _ZoneRow({required this.zone});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = zone.riskColor;

    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ZoneDetailScreen(zone: zone)),
        );
      },
      borderRadius: BorderRadius.circular(AppTheme.radiusSM),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceSM),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 40,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: AppTheme.spaceMD),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    zone.displayName,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (zone.region.isNotEmpty)
                    Text(
                      zone.region,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            RiskBadge(
              level: _parseRiskLevel(zone.riskLevelDisplay),
              size: RiskBadgeSize.small,
            ),
            const SizedBox(width: AppTheme.spaceSM),
            Icon(
              Icons.chevron_right,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  RiskLevel _parseRiskLevel(String level) {
    switch (level.toLowerCase()) {
      case 'kritik':
        return RiskLevel.critical;
      case 'yüksek':
        return RiskLevel.high;
      case 'orta':
        return RiskLevel.medium;
      case 'dikkat':
        return RiskLevel.attention;
      default:
        return RiskLevel.low;
    }
  }
}

class _DisclaimerCard extends StatelessWidget {
  const _DisclaimerCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: AppTheme.warningAmber.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceMD),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: AppTheme.warningAmber, size: 20),
            const SizedBox(width: AppTheme.spaceSM),
            Expanded(
              child: Text(
                'Bu uygulama deterministik deprem tahmini veya erken uyarı '
                'sistemi değildir. Kartlardaki sınıflar göreli model segment '
                'önceliğini gösterir; resmi tehlike sınıfı, kısa vadeli deprem '
                'olasılığı veya alarm değildir.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RawJsonExpander extends StatelessWidget {
  final Map<String, dynamic> status;
  const _RawJsonExpander({required this.status});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ExpansionTile(
        leading: Icon(Icons.code_outlined, color: theme.colorScheme.primary),
        title: Text(
          'Teknik detaylar (Status JSON)',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppTheme.spaceMD),
            color: theme.colorScheme.surfaceContainerHighest,
            child: SelectableText(
              const JsonEncoder.withIndent('  ').convert(status),
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveQuakesSummary extends StatefulWidget {
  final VoidCallback onGoLive;
  const _LiveQuakesSummary({required this.onGoLive});

  @override
  State<_LiveQuakesSummary> createState() => _LiveQuakesSummaryState();
}

class _LiveQuakesSummaryState extends State<_LiveQuakesSummary> {
  final _usgs = UsgsService();
  bool _loading = true;
  String? _error;
  List<LiveQuake> _quakes = [];
  DateTime? _fetchedAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // M4.5+ son 24 saat (M5+ bazen sifir olabiliyor)
      final list = await _usgs.fetchLast24h(minMag: 4.5);
      setState(() {
        _quakes = list.take(3).toList();
        _fetchedAt = DateTime.now();
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _timeAgo(DateTime t) {
    final diff = DateTime.now().toUtc().difference(t);
    if (diff.inMinutes < 1) return 'az önce';
    if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
    if (diff.inHours < 24) return '${diff.inHours} saat önce';
    return '${diff.inDays} gün önce';
  }

  Color _magColor(double mag) {
    if (mag >= 7.0) return AppTheme.criticalRed;
    if (mag >= 6.0) return AppTheme.highOrange;
    if (mag >= 5.0) return AppTheme.warningAmber;
    return AppTheme.mediumYellow;
  }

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
                Icon(Icons.flash_on, color: AppTheme.warningAmber, size: 20),
                const SizedBox(width: AppTheme.spaceSM),
                Expanded(
                  child: Text(
                    'Son 24 saat (M4.5+)',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (_loading)
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.colorScheme.primary,
                    ),
                  )
                else
                  IconButton(
                    icon: Icon(Icons.refresh, size: 20, color: theme.colorScheme.onSurfaceVariant),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: _load,
                    tooltip: 'Yenile',
                  ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceSM),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceSM),
                child: Text(
                  'USGS verisi alınamadı',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.errorRed,
                  ),
                ),
              )
            else if (_loading && _quakes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceMD),
                child: Center(
                  child: Text(
                    'Yükleniyor...',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else if (_quakes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceMD),
                child: Center(
                  child: Text(
                    'Son 24 saatte M4.5+ deprem yok',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              ..._quakes.map(_row),
            const SizedBox(height: AppTheme.spaceXS),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: widget.onGoLive,
                icon: Icon(Icons.arrow_forward, size: 16, color: theme.colorScheme.primary),
                label: Text(
                  'Tümü (Canlı sekmesi)',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(LiveQuake q) {
    final theme = Theme.of(context);
    final color = _magColor(q.magnitude);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceXS),
      child: Row(
        children: [
          Container(
            width: 44,
            padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceXS),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AppTheme.radiusSM),
            ),
            child: Text(
              q.magnitude.toStringAsFixed(1),
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: AppTheme.spaceMD),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  q.place,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '${_timeAgo(q.time)} - derinlik ${q.depth.toStringAsFixed(0)} km',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


class _TopCompareCard extends StatelessWidget {
  final List<ZoneModel> zones;
  const _TopCompareCard({required this.zones});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (zones.length < 2) return const SizedBox.shrink();

    final sorted = List<ZoneModel>.from(zones)
      ..sort((a, b) => b.riskSortKey.compareTo(a.riskSortKey));

    final zoneA = sorted[0];
    final zoneB = sorted[1];

    final scoreA = zoneA.riskScore ?? 0.0;
    final scoreB = zoneB.riskScore ?? 0.0;
    final delta = (scoreA - scoreB).abs();

    return Card(
      clipBehavior: Clip.hardEdge,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ZoneCompareScreen(
                zones: zones,
                initialZoneA: zoneA,
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spaceMD),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.compare_arrows, color: AppTheme.accentPurple, size: 20),
                  const SizedBox(width: AppTheme.spaceSM),
                  Expanded(
                    child: Text(
                      'En Riskli İki Bölge Karşılaştırması',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: theme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.spaceMD),
              Row(
                children: [
                  Expanded(child: _MiniZoneTile(zone: zoneA, accent: AppTheme.primaryBlue, tag: 'A')),
                  const SizedBox(width: AppTheme.spaceSM),
                  _DeltaChip(delta: delta),
                  const SizedBox(width: AppTheme.spaceSM),
                  Expanded(child: _MiniZoneTile(zone: zoneB, accent: AppTheme.warningAmber, tag: 'B')),
                ],
              ),
              const SizedBox(height: AppTheme.spaceSM),
              Center(
                child: Text(
                  'Detaylı karşılaştırma için dokunun',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniZoneTile extends StatelessWidget {
  final ZoneModel zone;
  final Color accent;
  final String tag;

  const _MiniZoneTile({
    required this.zone,
    required this.accent,
    required this.tag,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final riskColor = zone.riskColor;
    final score = zone.riskScore;

    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceSM),
      decoration: BoxDecoration(
        color: riskColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppTheme.radiusSM),
        border: Border(
          left: BorderSide(color: accent, width: 3),
          top: BorderSide(color: riskColor.withValues(alpha: 0.25)),
          right: BorderSide(color: riskColor.withValues(alpha: 0.25)),
          bottom: BorderSide(color: riskColor.withValues(alpha: 0.25)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(AppTheme.radiusXS),
                ),
                child: Text(
                  tag,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: AppTheme.spaceXS),
              Expanded(
                child: Text(
                  zone.displayName,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.spaceXS),
          Row(
            children: [
              RiskBadge(
                level: _parseRiskLevel(zone.riskLevelDisplay),
                size: RiskBadgeSize.small,
              ),
              const SizedBox(width: AppTheme.spaceXS),
              if (score != null)
                Text(
                  '${(score * 100).toStringAsFixed(0)}%',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: riskColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  RiskLevel _parseRiskLevel(String level) {
    switch (level.toLowerCase()) {
      case 'kritik':
        return RiskLevel.critical;
      case 'yüksek':
        return RiskLevel.high;
      case 'orta':
        return RiskLevel.medium;
      case 'dikkat':
        return RiskLevel.attention;
      default:
        return RiskLevel.low;
    }
  }
}

class _DeltaChip extends StatelessWidget {
  final double delta;
  const _DeltaChip({required this.delta});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.swap_horiz, size: 16, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(height: AppTheme.spaceXXS),
        Text(
          '${(delta * 100).toStringAsFixed(0)}%',
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: AppTheme.accentPurple,
          ),
        ),
        Text(
          'fark',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

