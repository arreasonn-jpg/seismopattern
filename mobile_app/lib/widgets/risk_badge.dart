import 'package:flutter/material.dart';
import '../theme/index.dart';

/// Risk seviyesi rozeti bileşeni
class RiskBadge extends StatefulWidget {
  final RiskLevel level;
  final RiskBadgeSize size;
  final bool showIcon;
  final bool showLabel;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;

  const RiskBadge({
    super.key,
    required this.level,
    this.size = RiskBadgeSize.medium,
    this.showIcon = true,
    this.showLabel = true,
    this.onTap,
    this.padding,
    this.borderRadius,
  });

  @override
  State<RiskBadge> createState() => _RiskBadgeState();
}

class _RiskBadgeState extends State<RiskBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Pulse animasyonu kaldirildi: surekli rebuild, hover'da kartlarin
    // kaybolmasina yol aciyordu. Badge artik stabil render edilir.
    if (false &&
        (widget.level == RiskLevel.critical ||
         widget.level == RiskLevel.high)) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = AppTheme.getRiskColor(widget.level);
    final label = AppTheme.getRiskLabel(widget.level);
    final icon = AppTheme.getRiskIcon(widget.level);

    final (hPadding, vPadding, fontSize, iconSize, spacing) = switch (
      widget.size
    ) {
      RiskBadgeSize.xsmall => (6.0, 2.0, 10.0, 10.0, 4.0),
      RiskBadgeSize.small => (8.0, 3.0, 11.0, 12.0, 5.0),
      RiskBadgeSize.medium => (12.0, 5.0, 12.0, 14.0, 6.0),
      RiskBadgeSize.large => (16.0, 8.0, 14.0, 18.0, 8.0),
      RiskBadgeSize.xlarge => (20.0, 10.0, 16.0, 22.0, 10.0),
    };

    final bgColor = color.withValues(alpha: 0.15);
    final borderColor = color.withValues(alpha: 0.4);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedBuilder(
        animation: _pulseController,
        builder: (context, child) {
          final scale = (widget.level == RiskLevel.critical ||
                  widget.level == RiskLevel.high)
              ? _pulseAnimation.value
              : 1.0;

          return Transform.scale(
            scale: scale,
            child: Semantics(
              label: 'Risk seviyesi: $label',
              button: widget.onTap != null,
              child: InkWell(
                onTap: widget.onTap,
                borderRadius: widget.borderRadius ??
                    BorderRadius.circular(_getRadius()),
                hoverColor: color.withValues(alpha: 0.1),
                focusColor: color.withValues(alpha: 0.15),
                child: Container(
                  padding: widget.padding ??
                      EdgeInsets.symmetric(
                        horizontal: hPadding,
                        vertical: vPadding,
                      ),
                  decoration: BoxDecoration(
                    color: _isHovered
                        ? color.withValues(alpha: 0.2)
                        : bgColor,
                    borderRadius: widget.borderRadius ??
                        BorderRadius.circular(_getRadius()),
                    border: Border.all(
                      color: _isHovered ? color : borderColor,
                      width: _isHovered ? 2 : 1,
                    ),
                    boxShadow: _isHovered
                        ? [
                            BoxShadow(
                              color: color.withValues(alpha: 0.3),
                              blurRadius: 8,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.showIcon) ...[
                        Icon(
                          icon,
                          size: iconSize,
                          color: color,
                        ),
                        SizedBox(width: spacing),
                      ],
                      if (widget.showLabel)
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: fontSize,
                            fontWeight: FontWeight.w600,
                            color: color,
                            letterSpacing: 0.2,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  double _getRadius() {
    return switch (widget.size) {
      RiskBadgeSize.xsmall => AppTheme.radiusXS,
      RiskBadgeSize.small => AppTheme.radiusSM,
      RiskBadgeSize.medium => AppTheme.radiusMD,
      RiskBadgeSize.large => AppTheme.radiusLG,
      RiskBadgeSize.xlarge => AppTheme.radiusXL,
    };
  }
}

/// Risk rozeti boyutları
enum RiskBadgeSize {
  xsmall,
  small,
  medium,
  large,
  xlarge,
}

/// Risk seviyesi göstergesi - dairesel indikatör
class RiskIndicator extends StatelessWidget {
  final RiskLevel level;
  final double size;
  final bool showPulse;
  final Color? backgroundColor;

  const RiskIndicator({
    super.key,
    required this.level,
    this.size = 12,
    this.showPulse = true,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.getRiskColor(level);
    final bgColor = backgroundColor ?? color.withValues(alpha: 0.2);

    return Stack(
      alignment: Alignment.center,
      children: [
        // Pulse ring for critical/high
        if (showPulse &&
            (level == RiskLevel.critical || level == RiskLevel.high))
          _PulseRing(color: color, size: size * 2.5),
        // Background circle
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: bgColor,
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 1.5),
          ),
        ),
        // Center dot
        Container(
          width: size * 0.5,
          height: size * 0.5,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
      ],
    );
  }
}

class _PulseRing extends StatefulWidget {
  final Color color;
  final double size;

  const _PulseRing({required this.color, required this.size});

  @override
  State<_PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<_PulseRing>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat();

    _scaleAnimation = Tween<double>(begin: 0.5, end: 1.5).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _opacityAnimation = Tween<double>(begin: 0.6, end: 0.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: Opacity(
            opacity: _opacityAnimation.value,
            child: Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: widget.color,
                  width: 2,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Risk seviyesi progress bar
class RiskLevelProgress extends StatelessWidget {
  final double value; // 0.0 - 1.0
  final double height;
  final BorderRadius? borderRadius;
  final bool showLabels;
  final bool animated;

  const RiskLevelProgress({
    super.key,
    required this.value,
    this.height = 8,
    this.borderRadius,
    this.showLabels = false,
    this.animated = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clampedValue = value.clamp(0.0, 1.0);
    final riskLevel = _valueToRiskLevel(clampedValue);
    final color = AppTheme.getRiskColor(riskLevel);
    final levels = RiskLevel.values
        .where((level) => level != RiskLevel.unknown)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showLabels)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'DÜŞÜK',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppTheme.getRiskColor(RiskLevel.low),
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'KRİTİK',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppTheme.getRiskColor(RiskLevel.critical),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        if (showLabels) const SizedBox(height: AppTheme.spaceXS),
        Stack(
          children: [
            // Background track
            Container(
              height: height,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: borderRadius ?? BorderRadius.circular(height / 2),
              ),
            ),
            // Risk level segments
            Row(
              children: levels.map((level) {
                final segmentWidth = 1.0 / levels.length;
                final segmentValue = (clampedValue - (levels.indexOf(level) * segmentWidth)) / segmentWidth;
                final fill = segmentValue.clamp(0.0, 1.0);
                
                return Expanded(
                  child: AnimatedContainer(
                    duration: animated ? AppTheme.durationNormal : Duration.zero,
                    curve: Curves.easeOut,
                    height: height,
                    decoration: BoxDecoration(
                      color: fill > 0 
                          ? AppTheme.getRiskColor(level).withValues(alpha: fill * 0.3 + 0.2)
                          : Colors.transparent,
                      borderRadius: level == RiskLevel.low
                          ? BorderRadius.only(
                              topLeft: Radius.circular(height / 2),
                              bottomLeft: Radius.circular(height / 2),
                            )
                          : level == RiskLevel.critical
                              ? BorderRadius.only(
                                  topRight: Radius.circular(height / 2),
                                  bottomRight: Radius.circular(height / 2),
                                )
                              : null,
                    ),
                  ),
                );
              }).toList(),
            ),
            // Progress indicator
            AnimatedContainer(
              duration: animated ? AppTheme.durationNormal : Duration.zero,
              curve: Curves.easeOut,
              height: height,
              width: MediaQuery.of(context).size.width * clampedValue,
              decoration: BoxDecoration(
                color: color,
                borderRadius: borderRadius ?? BorderRadius.circular(height / 2),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.4),
                    blurRadius: 4,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  RiskLevel _valueToRiskLevel(double value) {
    if (value >= 0.75) return RiskLevel.critical;
    if (value >= 0.60) return RiskLevel.high;
    if (value >= 0.45) return RiskLevel.medium;
    if (value >= 0.30) return RiskLevel.attention;
    return RiskLevel.low;
  }
}

/// Risk seviyesi legend/legend
class RiskLegend extends StatelessWidget {
  final double itemSpacing;
  final bool horizontal;
  final bool compact;

  const RiskLegend({
    super.key,
    this.itemSpacing = AppTheme.spaceMD,
    this.horizontal = true,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final levels = RiskLevel.values
        .where((level) => level != RiskLevel.unknown)
        .toList()
        .reversed
        .toList(); // Critical to Low

    final items = levels.map((level) {
      final color = AppTheme.getRiskColor(level);
      final label = AppTheme.getRiskLabel(level);
      final threshold = _getThreshold(level);

      return _RiskLegendItem(
        color: color,
        label: compact ? label.substring(0, 1) : label,
        fullLabel: compact ? null : label,
        threshold: compact ? null : threshold,
        compact: compact,
      );
    }).toList();

    if (horizontal) {
      return Wrap(
        spacing: itemSpacing,
        runSpacing: AppTheme.spaceSM,
        alignment: WrapAlignment.center,
        children: items,
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: items
          .expand((item) => [
                item,
                SizedBox(height: compact ? 4 : AppTheme.spaceSM),
              ])
          .toList(),
    );
  }

  String _getThreshold(RiskLevel level) {
    return switch (level) {
      RiskLevel.critical => '≥ 0.75',
      RiskLevel.high => '≥ 0.60',
      RiskLevel.medium => '≥ 0.45',
      RiskLevel.attention => '≥ 0.30',
      RiskLevel.low => '< 0.30',
      RiskLevel.unknown => '—',
    };
  }
}

class _RiskLegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final String? fullLabel;
  final String? threshold;
  final bool compact;

  const _RiskLegendItem({
    required this.color,
    required this.label,
    this.fullLabel,
    this.threshold,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: compact ? 10 : 14,
          height: compact ? 10 : 14,
          decoration: BoxDecoration(
            color: color,
            shape: compact ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: compact ? null : BorderRadius.circular(3),
          ),
        ),
        SizedBox(width: compact ? 4 : AppTheme.spaceSM),
        if (!compact) ...[
          Text(
            fullLabel ?? label,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
          if (threshold != null) ...[
            const SizedBox(width: AppTheme.spaceSM),
            Text(
              threshold!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ] else ...[
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ],
    );
  }
}