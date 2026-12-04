import 'package:flutter/material.dart';
import '../theme/index.dart';
import 'risk_badge.dart';

/// Olay beslemesi bileşeni - sismik olayları listeler
class EventFeed extends StatefulWidget {
  final List<FeedEvent> events;
  final FeedEvent? selectedEvent;
  final void Function(FeedEvent)? onEventTap;
  final void Function(FeedEvent)? onEventLongPress;
  final bool showFilters;
  final bool showMagnitudeFilter;
  final bool showTimeFilter;
  final bool showRegionFilter;
  final EventFeedVariant variant;
  final int maxVisibleItems;
  final bool autoScroll;
  final ScrollController? scrollController;

  const EventFeed({
    super.key,
    required this.events,
    this.selectedEvent,
    this.onEventTap,
    this.onEventLongPress,
    this.showFilters = true,
    this.showMagnitudeFilter = true,
    this.showTimeFilter = true,
    this.showRegionFilter = true,
    this.variant = EventFeedVariant.standard,
    this.maxVisibleItems = 50,
    this.autoScroll = false,
    this.scrollController,
  });

  @override
  State<EventFeed> createState() => _EventFeedState();
}

class _EventFeedState extends State<EventFeed>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late List<FeedEvent> _filteredEvents;
  double _minMagnitude = 0.0;
  DateTime? _startTime;
  DateTime? _endTime;
  String? _selectedRegion;
  bool _showFilters = true;
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: AppTheme.durationNormal,
      vsync: this,
    );
    _filteredEvents = List.from(widget.events);
    _applyFilters();
    _animationController.forward();
    
    if (widget.autoScroll) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToTop();
      });
    }
  }

  @override
  void didUpdateWidget(covariant EventFeed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.events != widget.events) {
      _filteredEvents = List.from(widget.events);
      _applyFilters();
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Semantics(
      label: 'Deprem olayları beslemesi, ${_filteredEvents.length} olay gösteriliyor',
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusLG),
          border: Border.all(
            color: theme.colorScheme.outline.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Filters
            if (widget.showFilters && _showFilters)
              _buildFilters(theme),
            
            // Filter toggle
            if (widget.showFilters)
              _buildFilterToggle(theme),
            
            // Results count
            _buildResultsHeader(theme),
            
            // Event list
            Expanded(
              child: _filteredEvents.isEmpty
                  ? _buildEmptyState(theme)
                  : _buildEventList(theme, isDark),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters(ThemeData theme) {
    return AnimatedContainer(
      duration: AppTheme.durationNormal,
      curve: Curves.easeInOut,
      padding: const EdgeInsets.all(AppTheme.spaceMD),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.filter_list_outlined,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: AppTheme.spaceSM),
              Text(
                'Filtreler',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: _clearFilters,
                child: Text('Temizle'),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.spaceMD),
          Wrap(
            spacing: AppTheme.spaceSM,
            runSpacing: AppTheme.spaceSM,
            children: [
              if (widget.showMagnitudeFilter) _buildMagnitudeFilter(theme),
              if (widget.showTimeFilter) _buildTimeFilter(theme),
              if (widget.showRegionFilter) _buildRegionFilter(theme),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMagnitudeFilter(ThemeData theme) {
    return SizedBox(
      width: 200,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Min. Büyüklük (Mw)',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
            ),
            child: Slider(
              value: _minMagnitude,
              min: 0.0,
              max: 9.0,
              divisions: 90,
              label: _minMagnitude.toStringAsFixed(1),
              onChanged: (value) {
                setState(() {
                  _minMagnitude = value;
                  _applyFilters();
                });
              },
              activeColor: AppTheme.getMagnitudeColor(_minMagnitude),
              inactiveColor: theme.colorScheme.outline.withValues(alpha: 0.3),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('0.0', style: theme.textTheme.labelSmall),
              Text(
                '${_minMagnitude.toStringAsFixed(1)}+',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppTheme.getMagnitudeColor(_minMagnitude),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTimeFilter(ThemeData theme) {
    return Row(
      children: [
        Expanded(
          child: _TimeFilterField(
            label: 'Başlangıç',
            value: _startTime,
            onChanged: (value) {
              setState(() {
                _startTime = value;
                _applyFilters();
              });
            },
          ),
        ),
        const SizedBox(width: AppTheme.spaceSM),
        Expanded(
          child: _TimeFilterField(
            label: 'Bitiş',
            value: _endTime,
            onChanged: (value) {
              setState(() {
                _endTime = value;
                _applyFilters();
              });
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRegionFilter(ThemeData theme) {
    final regions = _getUniqueRegions();
    
    return SizedBox(
      width: 200,
      child: DropdownButtonFormField<String>(
        value: _selectedRegion,
        decoration: InputDecoration(
          labelText: 'Bölge',
          labelStyle: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusSM),
            borderSide: BorderSide(
              color: theme.colorScheme.outline.withValues(alpha: 0.3),
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spaceSM,
            vertical: AppTheme.spaceXS,
          ),
          isDense: true,
        ),
        items: [
          const DropdownMenuItem(value: null, child: Text('Tümü')),
          ...regions.map((r) => DropdownMenuItem(value: r, child: Text(r))),
        ],
        onChanged: (value) {
          setState(() {
            _selectedRegion = value;
            _applyFilters();
          });
        },
        style: theme.textTheme.bodySmall,
      ),
    );
  }

  Widget _buildFilterToggle(ThemeData theme) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _showFilters = !_showFilters),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spaceMD,
            vertical: AppTheme.spaceSM,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _showFilters ? Icons.expand_less : Icons.expand_more,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppTheme.spaceXS),
              Text(
                _showFilters ? 'Filtreleri Gizle' : 'Filtreleri Göster',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultsHeader(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceMD,
        vertical: AppTheme.spaceSM,
      ),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.1),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Text(
            '${_filteredEvents.length} olay',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (_hasActiveFilters()) ...[
            const SizedBox(width: AppTheme.spaceSM),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spaceXS,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppTheme.radiusXS),
              ),
              child: Text(
                'Filtreli',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const Spacer(),
          if (widget.variant == EventFeedVariant.compact)
            _buildSortDropdown(theme),
        ],
      ),
    );
  }

  Widget _buildSortDropdown(ThemeData theme) {
    return PopupMenuButton<String>(
      icon: Icon(
        Icons.sort_outlined,
        size: 18,
        color: theme.colorScheme.onSurfaceVariant,
      ),
      itemBuilder: (context) => [
        const PopupMenuItem(value: 'time_desc', child: Text('En Yeni Önce')),
        const PopupMenuItem(value: 'time_asc', child: Text('En Eski Önce')),
        const PopupMenuItem(value: 'magnitude_desc', child: Text('En Büyük Büyüklük')),
        const PopupMenuItem(value: 'magnitude_asc', child: Text('En Küçük Büyüklük')),
      ],
      onSelected: (value) => _sortEvents(value),
    );
  }

  Widget _buildEventList(ThemeData theme, bool isDark) {
    final controller = widget.scrollController ?? _scrollController;
    final displayEvents = widget.maxVisibleItems > 0
        ? _filteredEvents.take(widget.maxVisibleItems).toList()
        : _filteredEvents;

    return ListView.separated(
      controller: controller,
      padding: const EdgeInsets.all(AppTheme.spaceSM),
      itemCount: displayEvents.length,
      separatorBuilder: (context, index) => const SizedBox(height: AppTheme.spaceXS),
      itemBuilder: (context, index) {
        final event = displayEvents[index];
        final isSelected = event == widget.selectedEvent;
        
        return AnimatedSwitcher(
          duration: AppTheme.durationFast,
          child: _EventFeedItem(
            key: ValueKey(event.id),
            event: event,
            isSelected: isSelected,
            variant: widget.variant,
            onTap: () => widget.onEventTap?.call(event),
            onLongPress: () => widget.onEventLongPress?.call(event),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceXL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.waves_outlined,
              size: 64,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
            ),
            const SizedBox(height: AppTheme.spaceMD),
            Text(
              'Olay bulunamadı',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppTheme.spaceXS),
            Text(
              _hasActiveFilters()
                  ? 'Filtrelerinizi genişletmeyi deneyin'
                  : 'Henüz sismik olay verisi yok',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.center,
            ),
            if (_hasActiveFilters()) ...[
              const SizedBox(height: AppTheme.spaceMD),
              TextButton(
                onPressed: _clearFilters,
                child: const Text('Filtreleri Temizle'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _applyFilters() {
    setState(() {
      _filteredEvents = widget.events.where((event) {
        // Magnitude filter
        if (event.magnitude < _minMagnitude) return false;
        
        // Time filter
        if (_startTime != null && event.time.isBefore(_startTime!)) return false;
        if (_endTime != null && event.time.isAfter(_endTime!)) return false;
        
        // Region filter
        if (_selectedRegion != null && event.region != _selectedRegion) return false;
        
        return true;
      }).toList();
      
      // Default sort: newest first
      _filteredEvents.sort((a, b) => b.time.compareTo(a.time));
    });
  }

  void _clearFilters() {
    setState(() {
      _minMagnitude = 0.0;
      _startTime = null;
      _endTime = null;
      _selectedRegion = null;
      _applyFilters();
    });
  }

  bool _hasActiveFilters() {
    return _minMagnitude > 0.0 || _startTime != null || _endTime != null || _selectedRegion != null;
  }

  void _sortEvents(String sortBy) {
    setState(() {
      switch (sortBy) {
        case 'time_desc':
          _filteredEvents.sort((a, b) => b.time.compareTo(a.time));
          break;
        case 'time_asc':
          _filteredEvents.sort((a, b) => a.time.compareTo(b.time));
          break;
        case 'magnitude_desc':
          _filteredEvents.sort((a, b) => b.magnitude.compareTo(a.magnitude));
          break;
        case 'magnitude_asc':
          _filteredEvents.sort((a, b) => a.magnitude.compareTo(b.magnitude));
          break;
      }
    });
  }

  void _scrollToTop() {
    final controller = widget.scrollController ?? _scrollController;
    if (controller.hasClients) {
      controller.animateTo(
        0,
        duration: AppTheme.durationNormal,
        curve: Curves.easeOut,
      );
    }
  }

  List<String> _getUniqueRegions() {
    final regions = widget.events.map((e) => e.region).where((r) => r.isNotEmpty).toSet();
    return regions.toList()..sort();
  }
}

/// Olay beslemesi öğesi
class _EventFeedItem extends StatefulWidget {
  final FeedEvent event;
  final bool isSelected;
  final EventFeedVariant variant;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const _EventFeedItem({
    super.key,
    required this.event,
    required this.isSelected,
    required this.variant,
    this.onTap,
    this.onLongPress,
  });

  @override
  State<_EventFeedItem> createState() => _EventFeedItemState();
}

class _EventFeedItemState extends State<_EventFeedItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: AppTheme.durationFast,
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.01).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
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
    final color = AppTheme.getMagnitudeColor(widget.event.magnitude);
    final riskColor = AppTheme.getRiskColor(widget.event.riskLevel);

    return MouseRegion(
      onEnter: (_) => _onHover(true),
      onExit: (_) => _onHover(false),
      child: AnimatedBuilder(
        animation: _animationController,
        builder: (context, child) {
          return Transform.scale(
            scale: _isHovered ? _scaleAnimation.value : 1.0,
            child: _buildItem(context, theme, isDark, color, riskColor),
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

  Widget _buildItem(
      BuildContext context, ThemeData theme, bool isDark, Color color, Color riskColor) {
    final bgColor = widget.isSelected
        ? theme.colorScheme.primary.withValues(alpha: 0.1)
        : (_isHovered
            ? theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
            : theme.colorScheme.surface);

    return Semantics(
      label: 'Deprem: Mw ${widget.event.magnitude.toStringAsFixed(1)}, ${widget.event.location}, ${_formatTime(widget.event.time)}',
      button: widget.onTap != null,
      selected: widget.isSelected,
      child: InkWell(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        hoverColor: color.withValues(alpha: 0.05),
        focusColor: color.withValues(alpha: 0.08),
        child: AnimatedContainer(
          duration: AppTheme.durationFast,
          curve: Curves.easeInOut,
          padding: EdgeInsets.all(
            widget.variant == EventFeedVariant.compact
                ? AppTheme.spaceSM
                : AppTheme.spaceMD,
          ),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(AppTheme.radiusMD),
            border: Border.all(
              color: widget.isSelected
                  ? theme.colorScheme.primary
                  : (_isHovered
                      ? color.withValues(alpha: 0.3)
                      : theme.colorScheme.outline.withValues(alpha: 0.1)),
              width: widget.isSelected ? 2 : 1,
            ),
            boxShadow: _isHovered
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Magnitude indicator
              _buildMagnitudeIndicator(color),
              const SizedBox(width: AppTheme.spaceMD),
              // Event details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header: location + time
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.event.location,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurface,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (widget.event.region.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  widget.event.region,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: AppTheme.spaceSM),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              _formatTime(widget.event.time),
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w500,
                                color: theme.colorScheme.onSurface,
                                fontFamily: 'monospace',
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _formatDate(widget.event.time),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTheme.spaceSM),
                    // Details row
                    Row(
                      children: [
                        // Magnitude
                        _DetailChip(
                          icon: Icons.straighten_outlined,
                          label: 'Mw ${widget.event.magnitude.toStringAsFixed(1)}',
                          color: color,
                        ),
                        const SizedBox(width: AppTheme.spaceSM),
                        // Depth
                        _DetailChip(
                          icon: Icons.arrow_downward_outlined,
                          label: '${widget.event.depth.toStringAsFixed(0)} km',
                          color: AppTheme.infoCyan,
                        ),
                        const SizedBox(width: AppTheme.spaceSM),
                        // Risk level
                        if (widget.event.riskLevel != RiskLevel.low)
                          RiskBadge(
                            level: widget.event.riskLevel,
                            size: RiskBadgeSize.small,
                          ),
                        const Spacer(),
                        // Type
                        if (widget.event.type != null)
                          _TypeChip(type: widget.event.type!),
                      ],
                    ),
                    // Additional info for detailed variant
                    if (widget.variant == EventFeedVariant.detailed &&
                        widget.event.additionalInfo != null) ...[
                      const SizedBox(height: AppTheme.spaceSM),
                      _buildAdditionalInfo(theme),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMagnitudeIndicator(Color color) {
    final size = widget.variant == EventFeedVariant.compact ? 40.0 : 48.0;
    final fontSize = widget.variant == EventFeedVariant.compact ? 12.0 : 14.0;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        border: Border.all(color: color, width: 2),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Mw',
              style: TextStyle(
                fontSize: fontSize * 0.6,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
            Text(
              widget.event.magnitude.toStringAsFixed(1),
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdditionalInfo(ThemeData theme) {
    final info = widget.event.additionalInfo!;
    
    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceSM),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppTheme.radiusSM),
      ),
      child: Wrap(
        spacing: AppTheme.spaceMD,
        runSpacing: AppTheme.spaceXS,
        children: [
          if (info['focal_mechanism'] != null)
            _InfoItem(
              icon: Icons.sync_alt_outlined,
              label: 'Mekanizma',
              value: info['focal_mechanism'].toString(),
            ),
          if (info['station_count'] != null)
            _InfoItem(
              icon: Icons.radio_outlined,
              label: 'İstasyon',
              value: info['station_count'].toString(),
            ),
          if (info['gap'] != null)
            _InfoItem(
              icon: Icons.gps_not_fixed_outlined,
              label: 'Açıklık',
              value: '${info['gap']}°',
            ),
          if (info['rms'] != null)
            _InfoItem(
              icon: Icons.speed_outlined,
              label: 'RMS',
              value: info['rms'].toString(),
            ),
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:${time.second.toString().padLeft(2, '0')}';
  }

  String _formatDate(DateTime time) {
    return '${time.day.toString().padLeft(2, '0')}.${time.month.toString().padLeft(2, '0')}.${time.year}';
  }
}

/// Detay çipi
class _DetailChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _DetailChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceXS,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppTheme.radiusXS),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

/// Tip çipi
class _TypeChip extends StatelessWidget {
  final String type;

  const _TypeChip({required this.type});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, color) = _parseType(type);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceXS,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppTheme.radiusXS),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  (String, Color) _parseType(String type) {
    final lower = type.toLowerCase();
    if (lower.contains('aftershock') || lower.contains('artçı')) {
      return ('Artçı', AppTheme.warningAmber);
    }
    if (lower.contains('foreshock') || lower.contains('öncü')) {
      return ('Öncü', AppTheme.infoCyan);
    }
    if (lower.contains('mainshock') || lower.contains('ana')) {
      return ('Ana Şok', AppTheme.errorRed);
    }
    if (lower.contains('swarm') || lower.contains('sürü')) {
      return ('Sürü', AppTheme.accentPurple);
    }
    return (type, AppTheme.primaryBlue);
  }
}

/// Bilgi öğesi
class _InfoItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          '$label: ',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }
}

/// Zaman filtresi alanı
class _TimeFilterField extends StatefulWidget {
  final String label;
  final DateTime? value;
  final void Function(DateTime?) onChanged;

  const _TimeFilterField({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  State<_TimeFilterField> createState() => _TimeFilterFieldState();
}

class _TimeFilterFieldState extends State<_TimeFilterField> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: _pickDateTime,
      borderRadius: BorderRadius.circular(AppTheme.radiusSM),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: widget.label,
          labelStyle: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusSM),
            borderSide: BorderSide(
              color: theme.colorScheme.outline.withValues(alpha: 0.3),
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spaceSM,
            vertical: AppTheme.spaceXS,
          ),
          isDense: true,
          suffixIcon: Icon(
            Icons.calendar_today_outlined,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        child: Text(
          widget.value != null
              ? '${widget.value!.day.toString().padLeft(2, '0')}.${widget.value!.month.toString().padLeft(2, '0')}.${widget.value!.year} ${widget.value!.hour.toString().padLeft(2, '0')}:${widget.value!.minute.toString().padLeft(2, '0')}'
              : 'Seçiniz',
          style: theme.textTheme.bodySmall?.copyWith(
            color: widget.value != null
                ? theme.colorScheme.onSurface
                : theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: widget.value ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    
    if (date != null && mounted) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(widget.value ?? DateTime.now()),
      );
      
      if (time != null && mounted) {
        final dateTime = DateTime(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        );
        widget.onChanged(dateTime);
      }
    }
  }
}

/// Besleme olayı veri modeli
class FeedEvent {
  final String id;
  final String location;
  final String region;
  final double magnitude;
  final double depth;
  final DateTime time;
  final RiskLevel riskLevel;
  final String? type;
  final Map<String, dynamic>? additionalInfo;

  const FeedEvent({
    required this.id,
    required this.location,
    required this.region,
    required this.magnitude,
    required this.depth,
    required this.time,
    required this.riskLevel,
    this.type,
    this.additionalInfo,
  });

  factory FeedEvent.fromJson(Map<String, dynamic> json) {
    return FeedEvent(
      id: json['id']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      region: json['region']?.toString() ?? '',
      magnitude: (json['magnitude'] as num?)?.toDouble() ?? 0.0,
      depth: (json['depth'] as num?)?.toDouble() ?? 0.0,
      time: DateTime.tryParse(json['time']?.toString() ?? '') ?? DateTime.now(),
      riskLevel: _parseRiskLevel(json['risk_level']),
      type: json['type']?.toString(),
      additionalInfo: json['additional_info'] as Map<String, dynamic>?,
    );
  }

  static RiskLevel _parseRiskLevel(dynamic value) {
    if (value == null) return RiskLevel.low;
    final str = value.toString().toLowerCase();
    if (str.contains('kritik') || str.contains('critical')) return RiskLevel.critical;
    if (str.contains('yüksek') || str.contains('high')) return RiskLevel.high;
    if (str.contains('orta') || str.contains('medium')) return RiskLevel.medium;
    if (str.contains('dikkat') || str.contains('attention')) return RiskLevel.attention;
    return RiskLevel.low;
  }
}

/// Besleme varyantları
enum EventFeedVariant {
  standard,
  compact,
  detailed,
}

/// Olay beslemesi başlığı
class EventFeedHeader extends StatelessWidget {
  final String title;
  final int eventCount;
  final int unreadCount;
  final VoidCallback? onRefresh;
  final VoidCallback? onSettings;

  const EventFeedHeader({
    super.key,
    required this.title,
    required this.eventCount,
    this.unreadCount = 0,
    this.onRefresh,
    this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: AppTheme.spaceSM),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spaceSM,
            vertical: 2,
          ),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AppTheme.radiusXS),
          ),
          child: Text(
            '$eventCount olay',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (unreadCount > 0) ...[
          const SizedBox(width: AppTheme.spaceSM),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.spaceSM,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: AppTheme.errorRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppTheme.radiusXS),
            ),
            child: Text(
              '$unreadCount yeni',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppTheme.errorRed,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        const Spacer(),
        if (onRefresh != null)
          IconButton(
            icon: const Icon(Icons.refresh_outlined),
            onPressed: onRefresh,
            tooltip: 'Yenile',
          ),
        if (onSettings != null)
          IconButton(
            icon: const Icon(Icons.tune_outlined),
            onPressed: onSettings,
            tooltip: 'Ayarlar',
          ),
      ],
    );
  }
}