import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/app_provider.dart';
import '../services/usgs_service.dart';
import '../theme/index.dart';
import '../widgets/index.dart';

class LiveScreen extends StatefulWidget {
  const LiveScreen({super.key});

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  final UsgsService _usgs = UsgsService();

  List<LiveQuake> _quakes = [];
  bool _loading = false;
  String? _error;
  DateTime? _lastUpdate;
  double _minMag = 4.0;
  Timer? _refreshTimer;
  String? _selectedId;
  String? _expandedId;

  @override
  void initState() {
    super.initState();
    _load();
    _refreshTimer = Timer.periodic(const Duration(seconds: 60), (_) => _load());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await _usgs.fetchLast24h(minMag: _minMag);
      if (mounted) {
        setState(() {
          _quakes = result;
          _lastUpdate = DateTime.now();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Color _magColor(double mag) {
    if (mag >= 7.0) return AppTheme.criticalRed;
    if (mag >= 6.0) return AppTheme.highOrange;
    if (mag >= 5.0) return AppTheme.warningAmber;
    if (mag >= 4.0) return AppTheme.primaryBlue;
    return AppTheme.lowGreen;
  }

  Color _alertColor(String? alert) {
    switch (alert) {
      case 'red':
        return AppTheme.criticalRed;
      case 'orange':
        return AppTheme.highOrange;
      case 'yellow':
        return AppTheme.warningAmber;
      case 'green':
        return AppTheme.lowGreen;
      default:
        return AppTheme.textMuted;
    }
  }

  double _magRadius(double mag) {
    return 4.0 + (mag - 3.0) * 4.0;
  }

  String _timeAgo(DateTime time) {
    final diff = DateTime.now().toUtc().difference(time);
    if (diff.inMinutes < 1) return 'az önce';
    if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
    if (diff.inHours < 24) return '${diff.inHours} saat önce';
    return '${diff.inDays} gün önce';
  }

  String _timeFull(DateTime time) {
    final local = time.toLocal();
    return '${local.day.toString().padLeft(2, '0')}.${local.month.toString().padLeft(2, '0')}.${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}:${local.second.toString().padLeft(2, '0')}';
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Widget _buildFilterBar(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.all(AppTheme.spaceMD),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spaceMD,
          vertical: AppTheme.spaceSM,
        ),
        child: Row(
          children: [
            Icon(Icons.filter_list, size: 20, color: theme.colorScheme.primary),
            const SizedBox(width: AppTheme.spaceSM),
            Text(
              'Min Mw:',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: AppTheme.spaceSM),
            Expanded(
              child: Slider(
                value: _minMag,
                min: 2.5,
                max: 7.0,
                divisions: 9,
                label: _minMag.toStringAsFixed(1),
                onChanged: (v) => setState(() => _minMag = v),
                onChangeEnd: (_) => _load(),
                activeColor: theme.colorScheme.primary,
                inactiveColor: theme.colorScheme.primary.withValues(alpha: 0.3),
              ),
            ),
            Text(
              _minMag.toStringAsFixed(1),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: AppTheme.spaceMD),
            IconButton(
              icon: _loading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: theme.colorScheme.primary,
                      ),
                    )
                  : Icon(Icons.refresh, color: theme.colorScheme.primary),
              tooltip: 'Yenile',
              onPressed: _loading ? null : _load,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBar(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceMD,
        vertical: AppTheme.spaceXS,
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: AppTheme.successGreen,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppTheme.spaceXS),
          Text(
            '${_quakes.length} deprem',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          if (_lastUpdate != null)
            Text(
              'Son güncelleme: ${_lastUpdate!.hour.toString().padLeft(2, '0')}:${_lastUpdate!.minute.toString().padLeft(2, '0')}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMapView(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.all(AppTheme.spaceMD),
      clipBehavior: Clip.hardEdge,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLG),
      ),
      child: EventFeed(
        events: _quakes.map((quake) => FeedEvent(
          id: quake.id,
          location: quake.place,
          region: quake.place,
          magnitude: quake.magnitude,
          depth: quake.depth,
          time: quake.time,
          riskLevel: RiskLevel.low,
          type: quake.magType,
          additionalInfo: {
            'station_count': quake.nst,
            'gap': quake.gap,
            'url': quake.url,
          },
        )).toList(),
        onEventTap: (event) {
          setState(() {
            _selectedId = event.id;
            _expandedId = event.id;
          });
          final url = event.additionalInfo?['url']?.toString();
          if (url != null && url.isNotEmpty) _openUrl(url);
        },
      ),
    );
  }

  Widget _buildDetailPanel(BuildContext context, LiveQuake q) {
    final theme = Theme.of(context);
    final color = _magColor(q.magnitude);

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceSM,
        vertical: AppTheme.spaceXS,
      ),
      padding: const EdgeInsets.all(AppTheme.spaceMD),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DetailRow(
            label: 'Magnitüd',
            value: '${q.magnitude.toStringAsFixed(1)} ${q.magType}',
            icon: Icons.speed,
            color: color,
          ),
          _DetailRow(
            label: 'Zaman (UTC)',
            value: _timeFull(q.time),
            icon: Icons.access_time,
          ),
          if (q.updated != null && q.updated != q.time)
            _DetailRow(
              label: 'Güncellendi',
              value: _timeFull(q.updated!),
              icon: Icons.update,
            ),
          _DetailRow(
            label: 'Koordinat',
            value: '${q.lat.toStringAsFixed(3)}, ${q.lon.toStringAsFixed(3)}',
            icon: Icons.place,
          ),
          _DetailRow(
            label: 'Derinlik',
            value: '${q.depth.toStringAsFixed(1)} km',
            icon: Icons.arrow_downward,
          ),
          if (q.felt != null && q.felt! > 0)
            _DetailRow(
              label: 'Hisseden',
              value: '${q.felt} kişi',
              icon: Icons.people,
            ),
          if (q.cdi != null)
            _DetailRow(
              label: 'CDI',
              value: q.cdi!.toStringAsFixed(1),
              icon: Icons.vibration,
            ),
          if (q.mmi != null)
            _DetailRow(
              label: 'MMI',
              value: q.mmi!.toStringAsFixed(1),
              icon: Icons.warning_amber,
            ),
          if (q.alert != null && q.alert!.isNotEmpty)
            _DetailRow(
              label: 'PAGER Alert',
              value: q.alert!.toUpperCase(),
              icon: Icons.notification_important,
              color: _alertColor(q.alert),
            ),
          if (q.tsunami == 1)
            _DetailRow(
              label: 'Tsunami',
              value: 'RİSK VAR',
              icon: Icons.tsunami,
              color: AppTheme.highOrange,
            ),
          if (q.sig != null)
            _DetailRow(
              label: 'Önem skoru',
              value: '${q.sig}',
              icon: Icons.star,
            ),
          if (q.status != null)
            _DetailRow(
              label: 'Durum',
              value: q.status == 'reviewed' ? 'Uzman incelemesi' : 'Otomatik',
              icon: Icons.verified,
            ),
          if (q.nst != null && q.nst! > 0)
            _DetailRow(
              label: 'İstasyon',
              value: '${q.nst}',
              icon: Icons.sensors,
            ),
          if (q.gap != null)
            _DetailRow(
              label: 'Azimut boşluk',
              value: '${q.gap!.toStringAsFixed(0)}°',
              icon: Icons.explore,
            ),
          if (q.rms != null)
            _DetailRow(
              label: 'RMS',
              value: q.rms!.toStringAsFixed(2),
              icon: Icons.query_stats,
            ),
          const SizedBox(height: AppTheme.spaceSM),
          if (q.url.isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _openUrl(q.url),
                icon: Icon(Icons.open_in_new, size: 16),
                label: Text(
                  'USGS sayfasında aç',
                  style: theme.textTheme.labelLarge,
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spaceMD,
                    vertical: AppTheme.spaceSM,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildQuakeListItem(BuildContext context, LiveQuake q) {
    final theme = Theme.of(context);
    final isSelected = _selectedId == q.id;
    final isExpanded = _expandedId == q.id;
    final color = _magColor(q.magnitude);

    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceSM,
        vertical: AppTheme.spaceXS,
      ),
      color: isSelected
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.3)
          : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        side: isSelected
            ? BorderSide(color: theme.colorScheme.primary, width: 2)
            : BorderSide.none,
      ),
      child: Column(
        children: [
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppTheme.spaceMD,
              vertical: AppTheme.spaceXS,
            ),
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.4),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  q.magnitude.toStringAsFixed(1),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            title: Text(
              q.place,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${_timeAgo(q.time)}, ${q.depth.toStringAsFixed(1)} km',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (q.tsunami == 1)
                  Icon(Icons.tsunami, color: AppTheme.highOrange, size: 18),
                const SizedBox(width: AppTheme.spaceXS),
                Icon(
                  isExpanded ? Icons.expand_less : Icons.expand_more,
                  size: 20,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            onTap: () {
              setState(() {
                _selectedId = q.id;
                _expandedId = isExpanded ? null : q.id;
              });
            },
          ),
          if (isExpanded) _buildDetailPanel(context, q),
        ],
      ),
    );
  }

  Widget _buildListView(BuildContext context) {
    final theme = Theme.of(context);

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(AppTheme.spaceMD),
        child: Card(
          color: AppTheme.warningAmber.withValues(alpha: 0.1),
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.spaceMD),
            child: Row(
              children: [
                Icon(Icons.error_outline, color: AppTheme.warningAmber, size: 20),
                const SizedBox(width: AppTheme.spaceSM),
                Expanded(
                  child: Text(
                    'USGS verisi alınamadı: $_error',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_quakes.isEmpty && !_loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spaceXL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off,
                size: 48,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: AppTheme.spaceMD),
              Text(
                'Bu filtre için son 24 saatte deprem yok',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceXS),
      itemCount: _quakes.length,
      itemBuilder: (context, i) => _buildQuakeListItem(context, _quakes[i]),
    );
  }

  Widget _buildFooter(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceMD,
        vertical: AppTheme.spaceSM,
      ),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 14, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: AppTheme.spaceXS),
          Expanded(
            child: Text(
              'Kaynak: USGS Earthquake Hazards Program',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            '60 sn otomatik yenileme',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: Column(
        children: [
          _buildFilterBar(context),
          _buildStatusBar(context),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 900;

                if (isWide) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceXS),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: _buildMapView(context),
                        ),
                        const SizedBox(width: AppTheme.spaceSM),
                        SizedBox(
                          width: 400,
                          child: Card(
                            margin: EdgeInsets.zero,
                            child: _buildListView(context),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return Column(
                  children: [
                    SizedBox(
                      height: 280,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceXS),
                        child: _buildMapView(context),
                      ),
                    ),
                    Divider(
                      height: 1,
                      color: theme.colorScheme.outlineVariant,
                    ),
                    Expanded(child: _buildListView(context)),
                  ],
                );
              },
            ),
          ),
          _buildFooter(context),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;
  final Color? color;

  const _DetailRow({
    required this.label,
    required this.value,
    this.icon,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceXXS),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color ?? theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: AppTheme.spaceXS),
          ],
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: color ?? theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
