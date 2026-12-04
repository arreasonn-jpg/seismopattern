import 'package:flutter/material.dart';
import '../theme/index.dart';

/// Metrik kartı bileşeni - doğrulama yöntemi, değer ve bağlam gösterir
class MetricCard extends StatefulWidget {
  final String title;
  final String value;
  final String? validationMethod;
  final String? dataset;
  final String? modelVersion;
  final double? confidenceIntervalLow;
  final double? confidenceIntervalHigh;
  final IconData? icon;
  final Color? color;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool showWarning;
  final String? warningText;
  final MetricCardVariant variant;

  const MetricCard({
    super.key,
    required this.title,
    required this.value,
    this.validationMethod,
    this.dataset,
    this.modelVersion,
    this.confidenceIntervalLow,
    this.confidenceIntervalHigh,
    this.icon,
    this.color,
    this.onTap,
    this.trailing,
    this.showWarning = false,
    this.warningText,
    this.variant = MetricCardVariant.standard,
  });

  const MetricCard.validated({
    super.key,
    required this.title,
    required this.value,
    required this.validationMethod,
    this.dataset,
    this.modelVersion,
    this.confidenceIntervalLow,
    this.confidenceIntervalHigh,
    this.icon,
    this.color,
    this.onTap,
    this.trailing,
    this.showWarning = true,
    this.warningText,
    this.variant = MetricCardVariant.standard,
  });

  @override
  State<MetricCard> createState() => _MetricCardState();
}

class _MetricCardState extends State<MetricCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  bool _isHovered = false;
  bool _isExpanded = false;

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final effectiveColor = widget.color ?? AppTheme.primaryBlue;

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
              child: _buildCard(context, theme, isDark, effectiveColor),
            ),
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
        ? color.withValues(alpha: 0.1)
        : color.withValues(alpha: 0.06);
    final borderColor = isDark
        ? color.withValues(alpha: 0.25)
        : color.withValues(alpha: 0.15);

    return Semantics(
      label: '${widget.title}: ${widget.value}',
      value: _buildSemanticsValue(),
      button: widget.onTap != null || _hasExpandableContent(),
      child: InkWell(
        onTap: _handleTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusLG),
        hoverColor: color.withValues(alpha: 0.05),
        focusColor: color.withValues(alpha: 0.08),
        child: AnimatedContainer(
          duration: AppTheme.durationNormal,
          curve: Curves.easeInOut,
          padding: EdgeInsets.all(
            widget.variant == MetricCardVariant.compact
                ? AppTheme.spaceMD
                : AppTheme.spaceLG,
          ),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(AppTheme.radiusLG),
            border: Border.all(
              color: _isHovered ? color.withValues(alpha: 0.5) : borderColor,
              width: _isHovered ? 2 : 1,
            ),
            boxShadow: _isHovered
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.12),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                      spreadRadius: 2,
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              _buildHeader(theme, color),
              const SizedBox(height: AppTheme.spaceMD),
              // Value
              _buildValue(theme, color),
              // Confidence interval
              if (widget.confidenceIntervalLow != null &&
                  widget.confidenceIntervalHigh != null) ...[
                const SizedBox(height: AppTheme.spaceSM),
                _buildConfidenceInterval(theme, color),
              ],
              // Expandable details
              if (_hasExpandableContent()) ...[
                const SizedBox(height: AppTheme.spaceMD),
                _buildExpandableDetails(theme),
              ],
              // Warning
              if (widget.showWarning) ...[
                const SizedBox(height: AppTheme.spaceSM),
                _buildWarning(theme),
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
        if (widget.icon != null) ...[
          Container(
            padding: const EdgeInsets.all(AppTheme.spaceXS),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppTheme.radiusSM),
            ),
            child: Icon(
              widget.icon,
              size: 18,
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
                widget.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                  letterSpacing: 0.2,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (widget.validationMethod != null) ...[
                const SizedBox(height: 4),
                _ValidationMethodChip(method: widget.validationMethod!),
              ],
            ],
          ),
        ),
        if (widget.trailing != null) widget.trailing!,
        if (_hasExpandableContent()) ...[
          const SizedBox(width: AppTheme.spaceSM),
          Icon(
            _isExpanded ? Icons.expand_less : Icons.expand_more,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ],
    );
  }

  Widget _buildValue(ThemeData theme, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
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
        if (widget.modelVersion != null) ...[
          const SizedBox(width: AppTheme.spaceSM),
          Tooltip(
            message: 'Model sürümü: ${widget.modelVersion}',
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spaceXS,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppTheme.radiusXS),
              ),
              child: Text(
                widget.modelVersion!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildConfidenceInterval(ThemeData theme, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceSM,
        vertical: AppTheme.spaceXS,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppTheme.radiusSM),
        border: Border.all(
          color: color.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.analytics_outlined,
            size: 14,
            color: color,
          ),
          const SizedBox(width: AppTheme.spaceXS),
          Text(
            'CI %95: [${widget.confidenceIntervalLow!.toStringAsFixed(3)}, ${widget.confidenceIntervalHigh!.toStringAsFixed(3)}]',
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w500,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandableDetails(ThemeData theme) {
    return AnimatedCrossFade(
      firstChild: const SizedBox.shrink(),
      secondChild: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(height: 1),
          const SizedBox(height: AppTheme.spaceSM),
          if (widget.dataset != null)
            _DetailRow(
              label: 'Veri Seti',
              value: widget.dataset!,
              icon: Icons.dataset_outlined,
            ),
          if (widget.modelVersion != null)
            _DetailRow(
              label: 'Model Sürümü',
              value: widget.modelVersion!,
              icon: Icons.tag_outlined,
            ),
          if (widget.validationMethod != null)
            _DetailRow(
              label: 'Doğrulama Yöntemi',
              value: widget.validationMethod!,
              icon: Icons.verified_outlined,
            ),
        ],
      ),
      crossFadeState: _isExpanded
          ? CrossFadeState.showSecond
          : CrossFadeState.showFirst,
      duration: AppTheme.durationNormal,
      sizeCurve: Curves.easeInOut,
    );
  }

  Widget _buildWarning(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceSM),
      decoration: BoxDecoration(
        color: AppTheme.warningAmber.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppTheme.radiusSM),
        border: Border.all(
          color: AppTheme.warningAmber.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 16,
            color: AppTheme.warningAmber,
          ),
          const SizedBox(width: AppTheme.spaceSM),
          Expanded(
            child: Text(
              widget.warningText ??
                  'Bu metrik belirli bir doğrulama yöntemine aittir ve genel performansı yansıtmayabilir.',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppTheme.warningAmber,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _handleTap() {
    if (widget.onTap != null) {
      widget.onTap!();
    } else if (_hasExpandableContent()) {
      setState(() => _isExpanded = !_isExpanded);
    }
  }

  bool _hasExpandableContent() {
    return widget.dataset != null ||
        widget.modelVersion != null ||
        widget.validationMethod != null;
  }

  String _buildSemanticsValue() {
    final parts = <String>[];
    if (widget.validationMethod != null) {
      parts.add('Doğrulama: ${widget.validationMethod}');
    }
    if (widget.dataset != null) {
      parts.add('Veri: ${widget.dataset}');
    }
    if (widget.modelVersion != null) {
      parts.add('Model: ${widget.modelVersion}');
    }
    return parts.join(', ');
  }
}

/// Doğrulama yöntemi çipi
class _ValidationMethodChip extends StatelessWidget {
  final String method;

  const _ValidationMethodChip({required this.method});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, color) = _parseMethod(method);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceXS,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTheme.radiusXS),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  (String, Color) _parseMethod(String method) {
    final lower = method.toLowerCase();
    if (lower.contains('cv') || lower.contains('cross')) {
      return ('CV', AppTheme.primaryBlue);
    }
    if (lower.contains('temporal') || lower.contains('time')) {
      return ('Temporal', AppTheme.infoCyan);
    }
    if (lower.contains('region') || lower.contains('spatial')) {
      return ('Spatial', AppTheme.successGreen);
    }
    if (lower.contains('calibration') || lower.contains('calib')) {
      return ('Calibration', AppTheme.warningAmber);
    }
    if (lower.contains('benchmark') || lower.contains('independent')) {
      return ('Benchmark', AppTheme.accentPurple);
    }
    if (lower.contains('prospective') || lower.contains('forward')) {
      return ('Prospective', AppTheme.errorRed);
    }
    return (method, AppTheme.primaryBlue);
  }
}

/// Detay satırı
class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _DetailRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spaceXS),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 14,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppTheme.spaceSM),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  value,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontFamily: 'monospace',
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Metrik kartı varyantları
enum MetricCardVariant {
  standard,
  compact,
  detailed,
}

/// Metrik kartı factory metotları
extension MetricCardFactory on MetricCard {
  /// Doğrulama yöntemi ile metrik kartı
  static MetricCard validated({
    required String title,
    required String value,
    required String validationMethod,
    String? dataset,
    String? modelVersion,
    double? ciLow,
    double? ciHigh,
    IconData? icon,
    Color? color,
    VoidCallback? onTap,
    bool showWarning = true,
  }) {
    return MetricCard(
      title: title,
      value: value,
      validationMethod: validationMethod,
      dataset: dataset,
      modelVersion: modelVersion,
      confidenceIntervalLow: ciLow,
      confidenceIntervalHigh: ciHigh,
      icon: icon,
      color: color,
      onTap: onTap,
      showWarning: showWarning,
      variant: MetricCardVariant.detailed,
    );
  }

  /// Kompakt metrik kartı
  static MetricCard compact({
    required String title,
    required String value,
    String? validationMethod,
    IconData? icon,
    Color? color,
    VoidCallback? onTap,
  }) {
    return MetricCard(
      title: title,
      value: value,
      validationMethod: validationMethod,
      icon: icon,
      color: color,
      onTap: onTap,
      variant: MetricCardVariant.compact,
    );
  }

  /// Basit metrik kartı
  static MetricCard simple({
    required String title,
    required String value,
    IconData? icon,
    Color? color,
    VoidCallback? onTap,
  }) {
    return MetricCard(
      title: title,
      value: value,
      icon: icon,
      color: color,
      onTap: onTap,
      variant: MetricCardVariant.standard,
    );
  }
}