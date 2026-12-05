import 'package:flutter/material.dart';
import '../theme/index.dart';
import 'risk_badge.dart';

/// Bölge kartı bileşeni - sismik bölge bilgilerini gösterir
class ZoneCard extends StatefulWidget {
  final String zoneId;
  final String zoneName;
  final double? riskScore;
  final RiskLevel riskLevel;
  final int eventCount;
  final double? maxMagnitude;
  final DateTime? lastEvent;
  final double? latitude;
  final double? longitude;
  final String? regionType;
  final VoidCallback? onTap;
  final VoidCallback? onCompare;
  final bool showComparison;
  final bool isSelected;
  final ZoneCardVariant variant;

  const ZoneCard({
    super.key,
    required this.zoneId,
    required this.zoneName,
    required this.riskScore,
    required this.riskLevel,
    required this.eventCount,
    this.maxMagnitude,
    this.lastEvent,
    this.latitude,
    this.longitude,
    this.regionType,
    this.onTap,
    this.onCompare,
    this.showComparison = false,
    this.isSelected = false,
    this.variant = ZoneCardVariant.standard,
  });

  @override
  State<ZoneCard> createState() => _ZoneCardState();
}

class _ZoneCardState extends State<ZoneCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _borderAnimation;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: AppTheme.durationFast,
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.015).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _borderAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final color = AppTheme.getRiskColor(widget.riskLevel);

    return MouseRegion(
      onEnter: (_) => _onHover(true),
      onExit: (_) => _onHover(false),
      child: AnimatedBuilder(
        animation: _animationController,
        builder: (context, child) {
          return Transform.scale(
            scale: _isHovered ? _scaleAnimation.value : 1.0,
            child: _buildCard(context, theme, isDark, color),
          );
        },
      ),
    );
  }

  void _onHover(bool hovered) {
    if (AppTheme.respectReducedMotion) return;
    setState(() => _isHovered = hovered);
    if (hovered) {
      _animationController.forward();
    } else {
      _animationController.reverse();
    }
  }

  Widget _buildCard(
      BuildContext context, ThemeData theme, bool isDark, Color color) {
    final bgColor = isDark
        ? color.withValues(alpha: 0.08)
        : color.withValues(alpha: 0.04);
    final borderColor = widget.isSelected
        ? color
        : (isDark
            ? color.withValues(alpha: 0.25)
            : color.withValues(alpha: 0.15));

    return Semantics(
      label: 'Bölge: ${widget.zoneName}, Sınıf: ${AppTheme.getRiskLabel(widget.riskLevel)}, Skor: ${widget.riskScore?.toStringAsFixed(2) ?? 'Veri yok'}',
      button: widget.onTap != null,
      selected: widget.isSelected,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusLG),
        hoverColor: color.withValues(alpha: 0.05),
        focusColor: color.withValues(alpha: 0.08),
        child: AnimatedContainer(
          duration: AppTheme.durationNormal,
          curve: Curves.easeInOut,
          padding: EdgeInsets.all(
            widget.variant == ZoneCardVariant.compact
                ? AppTheme.spaceMD
                : AppTheme.spaceLG,
          ),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(AppTheme.radiusLG),
            border: Border.all(
              color: borderColor,
              width: widget.isSelected ? 2.5 : (_isHovered ? 2 : 1),
            ),
            boxShadow: _isHovered || widget.isSelected
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.15),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                      spreadRadius: 2,
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header: Zone name + risk badge
              _buildHeader(theme, color),
              const SizedBox(height: AppTheme.spaceMD),
              // Risk score progress
              _buildRiskScore(theme, color),
              const SizedBox(height: AppTheme.spaceMD),
              // Stats row
              _buildStatsRow(theme),
              // Location info
              if (widget.latitude != null && widget.longitude != null) ...[
                const SizedBox(height: AppTheme.spaceSM),
                _buildLocationInfo(theme),
              ],
              // Last event
              if (widget.lastEvent != null) ...[
                const SizedBox(height: AppTheme.spaceSM),
                _buildLastEvent(theme),
              ],
              // Compare button
              if (widget.showComparison && widget.onCompare != null) ...[
                const SizedBox(height: AppTheme.spaceMD),
                _buildCompareButton(theme, color),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Zone icon
        Container(
          padding: const EdgeInsets.all(AppTheme.spaceSM),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppTheme.radiusMD),
          ),
          child: Icon(
            Icons.map_outlined,
            size: 20,
            color: color,
          ),
        ),
        const SizedBox(width: AppTheme.spaceMD),
        // Zone name and ID
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.zoneName,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                  letterSpacing: 0.1,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                'ID: ${widget.zoneId}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
        ),
        // Risk badge
        RiskBadge(
          level: widget.riskLevel,
          size: RiskBadgeSize.medium,
          showIcon: true,
        ),
      ],
    );
  }

  Widget _buildRiskScore(ThemeData theme, Color color) {
    final score = widget.riskScore;
    if (score == null || !score.isFinite) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Model skoru',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            'Veri yok',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      );
    }
    final scoreLevels = RiskLevel.values
        .where((level) => level != RiskLevel.unknown)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Model skoru',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              score.toStringAsFixed(3),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: color,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.spaceXS),
        // Progress bar
        Stack(
          children: [
            Container(
              width: double.infinity,
              height: 6,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            // Risk level segments
            Row(
              children: scoreLevels.asMap().entries.map((entry) {
                final level = entry.value;
                const thresholdEdges = [0.0, 0.30, 0.45, 0.60, 0.75, 1.0];
                final lower = thresholdEdges[entry.key];
                final upper = thresholdEdges[entry.key + 1];
                final fill = ((score - lower) / (upper - lower)).clamp(0.0, 1.0);
                
                return Expanded(
                  flex: ((upper - lower) * 100).round(),
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: fill > 0
                          ? AppTheme.getRiskColor(level).withValues(alpha: 0.3)
                          : Colors.transparent,
                      borderRadius: level == RiskLevel.low
                          ? const BorderRadius.only(
                              topLeft: Radius.circular(3),
                              bottomLeft: Radius.circular(3),
                            )
                          : level == RiskLevel.critical
                              ? const BorderRadius.only(
                                  topRight: Radius.circular(3),
                                  bottomRight: Radius.circular(3),
                                )
                              : null,
                    ),
                  ),
                );
              }).toList(),
            ),
            // Current score indicator
            FractionallySizedBox(
              widthFactor: score.clamp(0.0, 1.0).toDouble(),
              alignment: Alignment.centerLeft,
              child: AnimatedContainer(
                duration: AppTheme.durationNormal,
                curve: Curves.easeOut,
                height: 6,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.5),
                      blurRadius: 4,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        // Threshold labels
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: RiskLevel.values.where((level) => level != RiskLevel.unknown).toList().reversed.map((level) {
            return Text(
              _getLevelThreshold(level).toStringAsFixed(2),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                fontSize: 9,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  double _getLevelThreshold(RiskLevel level) {
    return switch (level) {
      RiskLevel.critical => 0.75,
      RiskLevel.high => 0.60,
      RiskLevel.medium => 0.45,
      RiskLevel.attention => 0.30,
      RiskLevel.low => 0.0,
      RiskLevel.unknown => 0.0,
    };
  }

  Widget _buildStatsRow(ThemeData theme) {
    return Row(
      children: [
        // Event count
        Expanded(
          child: _StatItem(
            icon: Icons.waves_outlined,
            label: 'Olay Sayısı',
            value: widget.eventCount.toString(),
            color: AppTheme.primaryBlue,
          ),
        ),
        // Max magnitude
        if (widget.maxMagnitude != null)
          Expanded(
            child: _StatItem(
              icon: Icons.straighten_outlined,
              label: 'Max Mw',
              value: widget.maxMagnitude!.toStringAsFixed(1),
              color: AppTheme.warningAmber,
            ),
          ),
        // Region type
        if (widget.regionType != null)
          Expanded(
            child: _StatItem(
              icon: Icons.category_outlined,
              label: 'Tip',
              value: widget.regionType!,
              color: AppTheme.infoCyan,
            ),
          ),
      ],
    );
  }

  Widget _buildLocationInfo(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceSM),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppTheme.radiusSM),
      ),
      child: Row(
        children: [
          Icon(
            Icons.location_on_outlined,
            size: 14,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppTheme.spaceXS),
          Text(
            'Lat: ${widget.latitude!.toStringAsFixed(3)}, Lon: ${widget.longitude!.toStringAsFixed(3)}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLastEvent(ThemeData theme) {
    final now = DateTime.now();
    final difference = now.difference(widget.lastEvent!);
    String timeAgo;

    if (difference.inDays > 0) {
      timeAgo = '${difference.inDays} gün önce';
    } else if (difference.inHours > 0) {
      timeAgo = '${difference.inHours} saat önce';
    } else if (difference.inMinutes > 0) {
      timeAgo = '${difference.inMinutes} dakika önce';
    } else {
      timeAgo = 'Az önce';
    }

    return Row(
      children: [
        Icon(
          Icons.access_time_outlined,
          size: 14,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: AppTheme.spaceXS),
        Text(
          'Son olay: $timeAgo',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: AppTheme.spaceSM),
        Text(
          '(${widget.lastEvent!.day}/${widget.lastEvent!.month}/${widget.lastEvent!.year})',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }

  Widget _buildCompareButton(ThemeData theme, Color color) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: widget.onCompare,
        icon: const Icon(Icons.compare_arrows_outlined, size: 16),
        label: const Text('Karşılaştır'),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color, width: 1.5),
          padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceSM),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusMD),
          ),
        ),
      ),
    );
  }
}

/// İstatistik öğesi
class _StatItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

/// Bölge kartı varyantları
enum ZoneCardVariant {
  standard,
  compact,
  detailed,
}

/// Bölge listesi/grid görünümü
class ZoneListView extends StatelessWidget {
  final List<ZoneCardData> zones;
  final void Function(ZoneCardData)? onZoneTap;
  final void Function(ZoneCardData)? onZoneCompare;
  final String? selectedZoneId;
  final bool showComparison;
  final ZoneCardVariant variant;
  final bool asGrid;

  const ZoneListView({
    super.key,
    required this.zones,
    this.onZoneTap,
    this.onZoneCompare,
    this.selectedZoneId,
    this.showComparison = false,
    this.variant = ZoneCardVariant.standard,
    this.asGrid = false,
  });

  @override
  Widget build(BuildContext context) {
    if (asGrid) {
      return _buildGrid(context);
    }
    return _buildList(context);
  }

  Widget _buildList(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(AppTheme.spaceMD),
      itemCount: zones.length,
      separatorBuilder: (context, index) => const SizedBox(height: AppTheme.spaceSM),
      itemBuilder: (context, index) {
        final zone = zones[index];
        return ZoneCard(
          zoneId: zone.zoneId,
          zoneName: zone.zoneName,
          riskScore: zone.riskScore,
          riskLevel: zone.riskLevel,
          eventCount: zone.eventCount,
          maxMagnitude: zone.maxMagnitude,
          lastEvent: zone.lastEvent,
          latitude: zone.latitude,
          longitude: zone.longitude,
          regionType: zone.regionType,
          onTap: () => onZoneTap?.call(zone),
          onCompare: () => onZoneCompare?.call(zone),
          showComparison: showComparison,
          isSelected: zone.zoneId == selectedZoneId,
          variant: variant,
        );
      },
    );
  }

  Widget _buildGrid(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(AppTheme.spaceMD),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 400,
        mainAxisSpacing: AppTheme.spaceMD,
        crossAxisSpacing: AppTheme.spaceMD,
        childAspectRatio: 1.1,
      ),
      itemCount: zones.length,
      itemBuilder: (context, index) {
        final zone = zones[index];
        return ZoneCard(
          zoneId: zone.zoneId,
          zoneName: zone.zoneName,
          riskScore: zone.riskScore,
          riskLevel: zone.riskLevel,
          eventCount: zone.eventCount,
          maxMagnitude: zone.maxMagnitude,
          lastEvent: zone.lastEvent,
          latitude: zone.latitude,
          longitude: zone.longitude,
          regionType: zone.regionType,
          onTap: () => onZoneTap?.call(zone),
          onCompare: () => onZoneCompare?.call(zone),
          showComparison: showComparison,
          isSelected: zone.zoneId == selectedZoneId,
          variant: variant,
        );
      },
    );
  }
}

/// Bölge kartı veri modeli
class ZoneCardData {
  final String zoneId;
  final String zoneName;
  final double riskScore;
  final RiskLevel riskLevel;
  final int eventCount;
  final double? maxMagnitude;
  final DateTime? lastEvent;
  final double? latitude;
  final double? longitude;
  final String? regionType;

  const ZoneCardData({
    required this.zoneId,
    required this.zoneName,
    required this.riskScore,
    required this.riskLevel,
    required this.eventCount,
    this.maxMagnitude,
    this.lastEvent,
    this.latitude,
    this.longitude,
    this.regionType,
  });

  factory ZoneCardData.fromJson(Map<String, dynamic> json) {
    return ZoneCardData(
      zoneId: json['zone_id']?.toString() ?? '',
      zoneName: json['zone_name']?.toString() ?? '',
      riskScore: (json['risk_score'] as num?)?.toDouble() ?? 0.0,
      riskLevel: _parseRiskLevel(json['risk_level']),
      eventCount: (json['event_count'] as num?)?.toInt() ?? 0,
      maxMagnitude: (json['max_magnitude'] as num?)?.toDouble(),
      lastEvent: json['last_event'] != null
          ? DateTime.tryParse(json['last_event'].toString())
          : null,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      regionType: json['region_type']?.toString(),
    );
  }

  static RiskLevel _parseRiskLevel(dynamic value) {
    if (value == null) return RiskLevel.unknown;
    final str = value.toString().toLowerCase();
    if (str.contains('kritik') || str.contains('critical')) return RiskLevel.critical;
    if (str.contains('yüksek') || str.contains('high')) return RiskLevel.high;
    if (str.contains('orta') || str.contains('medium')) return RiskLevel.medium;
    if (str.contains('dikkat') || str.contains('attention')) return RiskLevel.attention;
    return RiskLevel.unknown;
  }
}