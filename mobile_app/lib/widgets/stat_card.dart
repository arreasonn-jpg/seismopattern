import 'package:flutter/material.dart';
import '../theme/index.dart';

/// İstatistik kartı bileşeni - risk seviyesi, metrik değeri ve etiket gösterir
class StatCard extends StatefulWidget {
  final String label;
  final String value;
  final String? subtitle;
  final IconData? icon;
  final RiskLevel? riskLevel;
  final Color? customColor;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool showTrend;
  final double? trendValue;
  final TrendDirection? trendDirection;

  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.subtitle,
    this.icon,
    this.riskLevel,
    this.customColor,
    this.onTap,
    this.trailing,
    this.showTrend = false,
    this.trendValue,
    this.trendDirection,
  });

  @override
  State<StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<StatCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: AppTheme.durationFast,
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.02).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Color get _effectiveColor {
    if (widget.customColor != null) return widget.customColor!;
    if (widget.riskLevel != null) {
      return AppTheme.getRiskColor(widget.riskLevel!);
    }
    return AppTheme.primaryBlue;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return MouseRegion(
      onEnter: (_) => _onHover(true),
      onExit: (_) => _onHover(false),
      child: AnimatedBuilder(
        animation: _animationController,
        builder: (context, child) {
          return Transform.scale(
            scale: _isHovered ? _scaleAnimation.value : 1.0,
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: _buildCard(context, theme, isDark),
            ),
          );
        },
      ),
    );
  }

  void _onHover(bool hovered) {
    if (!AppTheme.respectReducedMotion) return;
    setState(() => _isHovered = hovered);
    if (hovered) {
      _animationController.forward();
    } else {
      _animationController.reverse();
    }
  }

  Widget _buildCard(BuildContext context, ThemeData theme, bool isDark) {
    final color = _effectiveColor;
    final bgColor = isDark
        ? color.withValues(alpha: 0.12)
        : color.withValues(alpha: 0.08);
    final borderColor = isDark
        ? color.withValues(alpha: 0.3)
        : color.withValues(alpha: 0.2);

    return Semantics(
      label: '${widget.label}: ${widget.value}',
      value: widget.subtitle,
      button: widget.onTap != null,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusLG),
        hoverColor: color.withValues(alpha: 0.06),
        focusColor: color.withValues(alpha: 0.1),
        child: Container(
          padding: const EdgeInsets.all(AppTheme.spaceLG),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(AppTheme.radiusLG),
            border: Border.all(color: borderColor, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: _isHovered ? 0.15 : 0.05),
                blurRadius: _isHovered ? 16 : 8,
                offset: Offset(0, _isHovered ? 4 : 2),
                spreadRadius: _isHovered ? 2 : 0,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header row: icon + label + trailing
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.icon != null) ...[
                    Container(
                      padding: const EdgeInsets.all(AppTheme.spaceXS),
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: BorderRadius.circular(AppTheme.radiusSM),
                      ),
                      child: Icon(
                        widget.icon,
                        size: 20,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: AppTheme.spaceSM),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.3,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (widget.subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            widget.subtitle!,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.7),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (widget.trailing != null) widget.trailing!,
                  if (widget.showTrend && widget.trendValue != null)
                    _buildTrendIndicator(theme),
                ],
              ),
              const SizedBox(height: AppTheme.spaceMD),
              // Value row
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(
                      widget.value,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                        letterSpacing: -0.5,
                        height: 1.1,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (widget.riskLevel != null) ...[
                    const SizedBox(width: AppTheme.spaceSM),
                    RiskBadge(
                      level: widget.riskLevel!,
                      size: RiskBadgeSize.small,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrendIndicator(ThemeData theme) {
    final isUp = widget.trendDirection == TrendDirection.up;
    final color = isUp ? AppTheme.successGreen : AppTheme.errorRed;
    final icon = isUp ? Icons.trending_up : Icons.trending_down;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceXS,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppTheme.radiusSM),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 2),
          Text(
            '${widget.trendValue!.abs().toStringAsFixed(1)}%',
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Trend yönü
enum TrendDirection {
  up,
  down,
  neutral,
}

/// StatCard için kolay factory metotları
extension StatCardFactory on StatCard {
  /// Risk seviyesine göre renkli kart oluştur
  static StatCard risk({
    required String label,
    required String value,
    required RiskLevel riskLevel,
    String? subtitle,
    IconData? icon,
    VoidCallback? onTap,
    bool showTrend = false,
    double? trendValue,
    TrendDirection? trendDirection,
  }) {
    return StatCard(
      label: label,
      value: value,
      subtitle: subtitle,
      icon: icon,
      riskLevel: riskLevel,
      onTap: onTap,
      showTrend: showTrend,
      trendValue: trendValue,
      trendDirection: trendDirection,
    );
  }

  /// Özel renkli kart oluştur
  static StatCard custom({
    required String label,
    required String value,
    required Color color,
    String? subtitle,
    IconData? icon,
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    return StatCard(
      label: label,
      value: value,
      subtitle: subtitle,
      icon: icon,
      customColor: color,
      onTap: onTap,
      trailing: trailing,
    );
  }

  /// Basit metrik kartı
  static StatCard metric({
    required String label,
    required String value,
    String? subtitle,
    IconData? icon,
    VoidCallback? onTap,
  }) {
    return StatCard(
      label: label,
      value: value,
      subtitle: subtitle,
      icon: icon,
      onTap: onTap,
    );
  }
}