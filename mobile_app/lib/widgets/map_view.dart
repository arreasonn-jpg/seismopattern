import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../theme/index.dart';
import 'risk_badge.dart';

/// Harita görünümü bileşeni - sismik bölgeleri ve olayları gösterir
class MapView extends StatefulWidget {
  final List<MapZone> zones;
  final List<MapEvent> events;
  final MapZone? selectedZone;
  final MapEvent? selectedEvent;
  final void Function(MapZone)? onZoneTap;
  final void Function(MapEvent)? onEventTap;
  final void Function(MapZone)? onZoneLongPress;
  final bool showZones;
  final bool showEvents;
  final bool showHeatmap;
  final double initialZoom;
  final LatLng? initialCenter;
  final MapViewStyle style;

  const MapView({
    super.key,
    required this.zones,
    this.events = const [],
    this.selectedZone,
    this.selectedEvent,
    this.onZoneTap,
    this.onEventTap,
    this.onZoneLongPress,
    this.showZones = true,
    this.showEvents = true,
    this.showHeatmap = false,
    this.initialZoom = 5.0,
    this.initialCenter,
    this.style = MapViewStyle.standard,
  });

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _pulseAnimation;
  final MapController _mapController = MapController();
  double _currentZoom = 5.0;
  LatLng _currentCenter = const LatLng(39.0, 35.0); // Türkiye merkezi
  MapZone? _hoveredZone;
  MapEvent? _hoveredEvent;

  @override
  void initState() {
    super.initState();
    _currentZoom = widget.initialZoom;
    _currentCenter = widget.initialCenter ?? const LatLng(39.0, 35.0);
    
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    
    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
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

    return Semantics(
      label: 'Sismik harita, ${widget.zones.length} bölge, ${widget.events.length} olay',
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radiusLG),
          border: Border.all(
            color: theme.colorScheme.outline.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Gercek harita (FlutterMap + native zon/olay katmanlari)
            _buildBaseMap(context, isDark),

            // Kontroller (zoom, konum) - harita ustunde
            _buildControlsOverlay(context),

            // Efsane (legend)
            _buildLegend(context),

            // Olcek cubugu (scale bar)
            _buildScaleBar(context),

            // Koordinat gosterimi
            _buildCoordinatesDisplay(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBaseMap(BuildContext context, bool isDark) {
    // Gercek, profesyonel harita: FlutterMap tile tabanli.
    // Bolge poligonlari ve olay isaretleri FlutterMap'in native katmanlariyla
    // cizilir (PolygonLayer/MarkerLayer) - dogru Web Mercator hizalamasi.
    final tileUrl = isDark
        ? 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png'
        : 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png';

    // Kamera degisimlerinde durumu senkronla (koordinat gosterimi icin).
    final options = MapOptions(
      initialCenter: _currentCenter,
      initialZoom: _currentZoom,
      minZoom: 2,
      maxZoom: 18,
      onPositionChanged: (camera, hasGesture) {
        if (hasGesture) {
          _currentZoom = camera.zoom;
          _currentCenter = camera.center;
        }
      },
    );

    final zonePolygons = <Polygon>[
      for (final z in widget.zones)
        if (z.polygon.isNotEmpty)
          Polygon(
            points: z.polygon,
            color: AppTheme.getRiskColor(z.riskLevel).withValues(alpha: 0.25),
            borderColor: AppTheme.getRiskColor(z.riskLevel),
            borderStrokeWidth: 2,
          ),
    ];

    final zoneMarkers = <Marker>[
      for (final z in widget.zones)
        Marker(
          point: z.center,
          width: 24,
          height: 24,
          child: GestureDetector(
            onTap: () => widget.onZoneTap?.call(z),
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.getRiskColor(z.riskLevel),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 4),
                ],
              ),
            ),
          ),
        ),
    ];

    final eventMarkers = <Marker>[
      for (final e in widget.events)
        Marker(
          point: e.location,
          width: 12,
          height: 12,
          child: GestureDetector(
            onTap: () => widget.onEventTap?.call(e),
            child: const Icon(Icons.circle, color: Colors.orange, size: 12),
          ),
        ),
    ];

    return FlutterMap(
      mapController: _mapController,
      options: options,
      children: [
        TileLayer(
          urlTemplate: tileUrl,
          userAgentPackageName: 'com.seismopattern.mobile_app',
          subdomains: const ['a', 'b', 'c', 'd'],
        ),
        if (widget.showZones) PolygonLayer(polygons: zonePolygons),
        if (widget.showZones) MarkerLayer(markers: zoneMarkers),
        if (widget.showEvents) MarkerLayer(markers: eventMarkers),
      ],
    );
  }

  Widget _buildHeatmapOverlay(BuildContext context) {
    return CustomPaint(
      size: Size.infinite,
      painter: _HeatmapPainter(
        events: widget.events,
        zoom: _currentZoom,
        center: _currentCenter,
      ),
    );
  }

  Widget _buildZonesLayer(BuildContext context) {
    return GestureDetector(
      onPanUpdate: _onPanUpdate,
      onScaleUpdate: _onScaleUpdate,
      child: CustomPaint(
        size: Size.infinite,
        painter: _ZonesPainter(
          zones: widget.zones,
          selectedZone: widget.selectedZone,
          hoveredZone: _hoveredZone,
          zoom: _currentZoom,
          center: _currentCenter,
          onZoneHitTest: _onZoneHitTest,
        ),
      ),
    );
  }

  Widget _buildEventsLayer(BuildContext context) {
    return CustomPaint(
      size: Size.infinite,
      painter: _EventsPainter(
        events: widget.events,
        selectedEvent: widget.selectedEvent,
        hoveredEvent: _hoveredEvent,
        zoom: _currentZoom,
        center: _currentCenter,
        onEventHitTest: _onEventHitTest,
      ),
    );
  }

  Widget _buildSelectedZoneHighlight(BuildContext context) {
    final zone = widget.selectedZone!;
    final screenPos = _latLngToScreen(zone.center);
    final color = AppTheme.getRiskColor(zone.riskLevel);
    
    return Positioned(
      left: screenPos.dx - 40,
      top: screenPos.dy - 40,
      child: AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, child) {
          return Transform.scale(
            scale: _pulseAnimation.value,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 3),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSelectedEventHighlight(BuildContext context) {
    final event = widget.selectedEvent!;
    final screenPos = _latLngToScreen(event.location);
    final color = AppTheme.getMagnitudeColor(event.magnitude);
    
    return Positioned(
      left: screenPos.dx - 20,
      top: screenPos.dy - 20,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 3),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.5),
              blurRadius: 8,
              spreadRadius: 2,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlsOverlay(BuildContext context) {
    return Positioned(
      top: AppTheme.spaceMD,
      right: AppTheme.spaceMD,
      child: Column(
        children: [
          _MapControlButton(
            icon: Icons.add,
            onPressed: () => setState(() => _currentZoom = (_currentZoom + 1).clamp(2.0, 18.0)),
            tooltip: 'Yakınlaştır',
          ),
          const SizedBox(height: AppTheme.spaceXS),
          _MapControlButton(
            icon: Icons.remove,
            onPressed: () => setState(() => _currentZoom = (_currentZoom - 1).clamp(2.0, 18.0)),
            tooltip: 'Uzaklaştır',
          ),
          const SizedBox(height: AppTheme.spaceXS),
          _MapControlButton(
            icon: Icons.my_location,
            onPressed: _resetView,
            tooltip: 'Varsayılan görünüm',
          ),
          const SizedBox(height: AppTheme.spaceXS),
          _MapControlButton(
            icon: Icons.layers_outlined,
            onPressed: _showLayerOptions,
            tooltip: 'Katman seçenekleri',
          ),
        ],
      ),
    );
  }

  Widget _buildLegend(BuildContext context) {
    final theme = Theme.of(context);
    
    return Positioned(
      bottom: AppTheme.spaceMD,
      left: AppTheme.spaceMD,
      child: Container(
        padding: const EdgeInsets.all(AppTheme.spaceSM),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(AppTheme.radiusMD),
          border: Border.all(
            color: theme.colorScheme.outline.withValues(alpha: 0.3),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Risk Seviyeleri',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppTheme.spaceXS),
            ...RiskLevel.values.reversed.map((level) {
              final color = AppTheme.getRiskColor(level);
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.3),
                        border: Border.all(color: color, width: 1.5),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppTheme.getRiskLabel(level),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              );
            }),
            if (widget.showEvents) ...[
              const Divider(height: AppTheme.spaceSM),
              Text(
                'Deprem Büyüklüğü',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppTheme.spaceXS),
              ..._magnitudeLegendItems(theme),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _magnitudeLegendItems(ThemeData theme) {
    final magnitudes = [4.0, 5.0, 6.0, 7.0, 8.0];
    return magnitudes.map((mag) {
      final color = AppTheme.getMagnitudeColor(mag);
      final size = _magnitudeToSize(mag);
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.3),
                border: Border.all(color: color, width: 1.5),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'Mw ≥ ${mag.toStringAsFixed(1)}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  Widget _buildScaleBar(BuildContext context) {
    final theme = Theme.of(context);
    final kmPerDegree = 111.0; // Approximate
    final scaleKm = (kmPerDegree * 360 / (256 * (1 << _currentZoom.floor()))).round();
    
    return Positioned(
      bottom: AppTheme.spaceMD,
      right: AppTheme.spaceMD,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spaceSM,
          vertical: AppTheme.spaceXS,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(AppTheme.radiusSM),
          border: Border.all(
            color: theme.colorScheme.outline.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 2,
              color: theme.colorScheme.onSurface,
            ),
            const SizedBox(width: AppTheme.spaceXS),
            Text(
              '≈ ${scaleKm} km',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoordinatesDisplay(BuildContext context) {
    final theme = Theme.of(context);
    
    return Positioned(
      top: AppTheme.spaceMD,
      left: AppTheme.spaceMD,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spaceSM,
          vertical: AppTheme.spaceXS,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(AppTheme.radiusSM),
          border: Border.all(
            color: theme.colorScheme.outline.withValues(alpha: 0.3),
          ),
        ),
        child: Text(
          'Lat: ${_currentCenter.latitude.toStringAsFixed(3)}°\nLon: ${_currentCenter.longitude.toStringAsFixed(3)}°',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface,
            fontFamily: 'monospace',
            height: 1.3,
          ),
        ),
      ),
    );
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final deltaLat = -details.delta.dy * 0.01 / _currentZoom;
    final deltaLon = details.delta.dx * 0.01 / _currentZoom;
    setState(() {
      _currentCenter = LatLng(
        _currentCenter.latitude + deltaLat,
        _currentCenter.longitude + deltaLon,
      );
    });
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (details.scale != 1.0) {
      setState(() {
        _currentZoom = (_currentZoom * details.scale).clamp(2.0, 18.0);
      });
    }
  }

  void _onZoneHitTest(MapZone? zone) {
    setState(() => _hoveredZone = zone);
  }

  void _onEventHitTest(MapEvent? event) {
    setState(() => _hoveredEvent = event);
  }

  void _resetView() {
    setState(() {
      _currentZoom = widget.initialZoom;
      _currentCenter = widget.initialCenter ?? const LatLng(39.0, 35.0);
    });
  }

  void _showLayerOptions() {
    showModalBottomSheet(
      context: context,
      builder: (context) => _LayerOptionsSheet(
        showZones: widget.showZones,
        showEvents: widget.showEvents,
        showHeatmap: widget.showHeatmap,
        onChanged: (zones, events, heatmap) {
          // Would need callback to parent to update
        },
      ),
    );
  }

  Offset _latLngToScreen(LatLng latLng) {
    // Simplified projection - in real app would use proper map projection
    final width = MediaQuery.of(context).size.width;
    final height = MediaQuery.of(context).size.height;
    
    final x = (latLng.longitude - _currentCenter.longitude) * width / 10 * _currentZoom + width / 2;
    final y = (_currentCenter.latitude - latLng.latitude) * height / 10 * _currentZoom + height / 2;
    
    return Offset(x, y);
  }

  double _magnitudeToSize(double magnitude) {
    return (magnitude - 3.0) * 3 + 6; // 6-21 range for Mw 4-8
  }
}

/// Harita kontrol butonu
class _MapControlButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final String tooltip;

  const _MapControlButton({
    required this.icon,
    required this.onPressed,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Tooltip(
      message: tooltip,
      child: Material(
        color: theme.colorScheme.surface.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(AppTheme.radiusSM),
        elevation: 2,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppTheme.radiusSM),
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            child: Icon(icon, size: 20, color: theme.colorScheme.onSurface),
          ),
        ),
      ),
    );
  }
}

/// Katman seçenekleri bottom sheet
class _LayerOptionsSheet extends StatelessWidget {
  final bool showZones;
  final bool showEvents;
  final bool showHeatmap;
  final void Function(bool, bool, bool) onChanged;

  const _LayerOptionsSheet({
    required this.showZones,
    required this.showEvents,
    required this.showHeatmap,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceLG),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Harita Katmanları',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppTheme.spaceMD),
          _LayerTile(
            title: 'Sismik Bölgeler',
            subtitle: 'Risk seviyelerine göre renklendirilmiş bölgeler',
            value: showZones,
            onChanged: (v) => onChanged(v, showEvents, showHeatmap),
            icon: Icons.map_outlined,
          ),
          _LayerTile(
            title: 'Deprem Olayları',
            subtitle: 'Büyüklüğe göre boyutlandırılmış olay noktaları',
            value: showEvents,
            onChanged: (v) => onChanged(showZones, v, showHeatmap),
            icon: Icons.waves_outlined,
          ),
          _LayerTile(
            title: 'Isı Haritası',
            subtitle: 'Sismik aktivite yoğunluğunu gösterir',
            value: showHeatmap,
            onChanged: (v) => onChanged(showZones, showEvents, v),
            icon: Icons.thermostat_outlined,
          ),
        ],
      ),
    );
  }
}

class _LayerTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final void Function(bool) onChanged;
  final IconData icon;

  const _LayerTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return ListTile(
      leading: Icon(icon, color: theme.colorScheme.primary),
      title: Text(title, style: theme.textTheme.titleSmall),
      subtitle: Text(subtitle, style: theme.textTheme.bodySmall),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeColor: theme.colorScheme.primary,
      ),
      onTap: () => onChanged(!value),
      contentPadding: EdgeInsets.zero,
    );
  }
}

/// Harita stilleri
enum MapViewStyle {
  standard,
  satellite,
  terrain,
  dark,
  light,
}

/// Bölge verisi
class MapZone {
  final String id;
  final String name;
  final List<LatLng> polygon;
  final LatLng center;
  final double riskScore;
  final RiskLevel riskLevel;
  final int eventCount;
  final double? maxMagnitude;

  const MapZone({
    required this.id,
    required this.name,
    required this.polygon,
    required this.center,
    required this.riskScore,
    required this.riskLevel,
    required this.eventCount,
    this.maxMagnitude,
  });
}

/// Olay verisi
class MapEvent {
  final String id;
  final LatLng location;
  final double magnitude;
  final double depth;
  final DateTime time;
  final String? type;

  const MapEvent({
    required this.id,
    required this.location,
    required this.magnitude,
    required this.depth,
    required this.time,
    this.type,
  });
}

/// Koordinat sınıfı
class LatLng {
  final double latitude;
  final double longitude;

  const LatLng(this.latitude, this.longitude);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LatLng &&
          runtimeType == other.runtimeType &&
          latitude == other.latitude &&
          longitude == other.longitude;

  @override
  int get hashCode => latitude.hashCode ^ longitude.hashCode;

  @override
  String toString() => 'LatLng($latitude, $longitude)';
}

/// Base map painter
class _BaseMapPainter extends CustomPainter {
  final MapViewStyle style;
  final bool isDark;
  final double zoom;
  final LatLng center;

  _BaseMapPainter({
    required this.style,
    required this.isDark,
    required this.zoom,
    required this.center,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = isDark ? AppTheme.surfaceDark : AppTheme.surfaceLight
      ..style = PaintingStyle.fill;
    
    canvas.drawRect(Offset.zero & size, paint);
    
    // Draw grid lines
    _drawGrid(canvas, size);
    
    // Draw coastlines/borders (simplified)
    _drawBorders(canvas, size);
  }

  void _drawGrid(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = (isDark ? AppTheme.borderDark : AppTheme.borderLight).withValues(alpha: 0.3)
      ..strokeWidth = 0.5;
    
    final gridSpacing = 50.0 * zoom / 5.0;
    
    for (double x = 0; x < size.width; x += gridSpacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += gridSpacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  void _drawBorders(Canvas canvas, Size size) {
    // Simplified Turkey outline
    final paint = Paint()
      ..color = (isDark ? AppTheme.borderDark : AppTheme.borderLight).withValues(alpha: 0.5)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    
    // This would be replaced with actual GeoJSON data
    final path = Path();
    // Simplified Turkey polygon
    path.moveTo(size.width * 0.2, size.height * 0.3);
    path.lineTo(size.width * 0.8, size.height * 0.25);
    path.lineTo(size.width * 0.85, size.height * 0.6);
    path.lineTo(size.width * 0.75, size.height * 0.75);
    path.lineTo(size.width * 0.3, size.height * 0.8);
    path.lineTo(size.width * 0.15, size.height * 0.5);
    path.close();
    
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is _BaseMapPainter &&
        oldDelegate.style != style &&
        oldDelegate.isDark != isDark &&
        oldDelegate.zoom != zoom &&
        oldDelegate.center != center;
  }
}

/// Zones painter
class _ZonesPainter extends CustomPainter {
  final List<MapZone> zones;
  final MapZone? selectedZone;
  final MapZone? hoveredZone;
  final double zoom;
  final LatLng center;
  final void Function(MapZone?) onZoneHitTest;

  _ZonesPainter({
    required this.zones,
    this.selectedZone,
    this.hoveredZone,
    required this.zoom,
    required this.center,
    required this.onZoneHitTest,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final zone in zones) {
      final isSelected = zone == selectedZone;
      final isHovered = zone == hoveredZone;
      final color = AppTheme.getRiskColor(zone.riskLevel);
      
      final paint = Paint()
        ..color = color.withValues(alpha: isSelected || isHovered ? 0.4 : 0.2)
        ..style = PaintingStyle.fill;
      
      final borderPaint = Paint()
        ..color = isSelected || isHovered ? color : color.withValues(alpha: 0.6)
        ..strokeWidth = isSelected ? 3 : (isHovered ? 2 : 1.5)
        ..style = PaintingStyle.stroke;
      
      final path = _polygonToPath(zone.polygon, size);
      canvas.drawPath(path, paint);
      canvas.drawPath(path, borderPaint);
      
      // Draw label
      if (zoom > 4) {
        _drawZoneLabel(canvas, size, zone, color);
      }
    }
  }

  Path _polygonToPath(List<LatLng> polygon, Size size) {
    final path = Path();
    if (polygon.isEmpty) return path;
    
    final first = _latLngToScreen(polygon.first, size);
    path.moveTo(first.dx, first.dy);
    
    for (int i = 1; i < polygon.length; i++) {
      final point = _latLngToScreen(polygon[i], size);
      path.lineTo(point.dx, point.dy);
    }
    path.close();
    return path;
  }

  void _drawZoneLabel(Canvas canvas, Size size, MapZone zone, Color color) {
    final center = _latLngToScreen(zone.center, size);
    final textPainter = TextPainter(
      text: TextSpan(
        text: zone.name,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
          shadows: [
            Shadow(
              color: Colors.black.withValues(alpha: 0.5),
              offset: const Offset(0, 1),
              blurRadius: 2,
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(center.dx - textPainter.width / 2, center.dy - textPainter.height / 2),
    );
  }

  Offset _latLngToScreen(LatLng latLng, Size size) {
    final x = (latLng.longitude - center.longitude) * size.width / 10 * zoom + size.width / 2;
    final y = (center.latitude - latLng.latitude) * size.height / 10 * zoom + size.height / 2;
    return Offset(x, y);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is _ZonesPainter &&
        oldDelegate.zones != zones &&
        oldDelegate.selectedZone != selectedZone &&
        oldDelegate.hoveredZone != hoveredZone &&
        oldDelegate.zoom != zoom &&
        oldDelegate.center != center;
  }
}

/// Events painter
class _EventsPainter extends CustomPainter {
  final List<MapEvent> events;
  final MapEvent? selectedEvent;
  final MapEvent? hoveredEvent;
  final double zoom;
  final LatLng center;
  final void Function(MapEvent?) onEventHitTest;

  _EventsPainter({
    required this.events,
    this.selectedEvent,
    this.hoveredEvent,
    required this.zoom,
    required this.center,
    required this.onEventHitTest,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final event in events) {
      final isSelected = event == selectedEvent;
      final isHovered = event == hoveredEvent;
      final color = AppTheme.getMagnitudeColor(event.magnitude);
      final radius = _magnitudeToRadius(event.magnitude);
      
      final screenPos = _latLngToScreen(event.location, size);
      
      // Pulse for selected/hovered
      if (isSelected || isHovered) {
        final pulsePaint = Paint()
          ..color = color.withValues(alpha: 0.3)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(screenPos, radius * 2, pulsePaint);
      }
      
      // Main circle
      final paint = Paint()
        ..color = color.withValues(alpha: 0.8)
        ..style = PaintingStyle.fill;
      
      final borderPaint = Paint()
        ..color = isSelected || isHovered ? color : color.withValues(alpha: 0.6)
        ..strokeWidth = isSelected ? 3 : (isHovered ? 2 : 1)
        ..style = PaintingStyle.stroke;
      
      canvas.drawCircle(screenPos, radius, paint);
      canvas.drawCircle(screenPos, radius, borderPaint);
      
      // Magnitude label for large events
      if (event.magnitude >= 6.0 && zoom > 5) {
        _drawMagnitudeLabel(canvas, screenPos, event.magnitude, color);
      }
    }
  }

  double _magnitudeToRadius(double magnitude) {
    return (magnitude - 3.0) * 2.5 + 4; // 4-16.5 range for Mw 4-8
  }

  void _drawMagnitudeLabel(Canvas canvas, Offset pos, double magnitude, Color color) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: 'Mw ${magnitude.toStringAsFixed(1)}',
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w700,
          shadows: [
            Shadow(
              color: Colors.black.withValues(alpha: 0.5),
              offset: const Offset(0, 1),
              blurRadius: 2,
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(pos.dx - textPainter.width / 2, pos.dy - 20),
    );
  }

  Offset _latLngToScreen(LatLng latLng, Size size) {
    final x = (latLng.longitude - center.longitude) * size.width / 10 * zoom + size.width / 2;
    final y = (center.latitude - latLng.latitude) * size.height / 10 * zoom + size.height / 2;
    return Offset(x, y);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is _EventsPainter &&
        oldDelegate.events != events &&
        oldDelegate.selectedEvent != selectedEvent &&
        oldDelegate.hoveredEvent != hoveredEvent &&
        oldDelegate.zoom != zoom &&
        oldDelegate.center != center;
  }
}

/// Heatmap painter
class _HeatmapPainter extends CustomPainter {
  final List<MapEvent> events;
  final double zoom;
  final LatLng center;

  _HeatmapPainter({
    required this.events,
    required this.zoom,
    required this.center,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Simplified heatmap - in production would use proper kernel density estimation
    final gridSize = 30.0;
    final cols = (size.width / gridSize).ceil();
    final rows = (size.height / gridSize).ceil();
    
    // Calculate density grid
    final density = List.generate(rows, (_) => List.filled(cols, 0.0));
    
    for (final event in events) {
      final pos = _latLngToScreen(event.location, size);
      final col = (pos.dx / gridSize).floor().clamp(0, cols - 1);
      final row = (pos.dy / gridSize).floor().clamp(0, rows - 1);
      
      // Add weighted density
      final weight = event.magnitude / 8.0; // Normalize by max magnitude
      for (int dr = -2; dr <= 2; dr++) {
        for (int dc = -2; dc <= 2; dc++) {
          final r = row + dr;
          final c = col + dc;
          if (r >= 0 && r < rows && c >= 0 && c < cols) {
            final dist = (dr * dr + dc * dc).toDouble();
            density[r][c] += weight * (1.0 - dist / 8.0).clamp(0.0, 1.0);
          }
        }
      }
    }
    
    // Find max density for normalization
    double maxDensity = 0;
    for (final row in density) {
      for (final val in row) {
        if (val > maxDensity) maxDensity = val;
      }
    }
    
    if (maxDensity == 0) return;
    
    // Draw heatmap cells
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final normalized = density[r][c] / maxDensity;
        if (normalized < 0.1) continue;
        
        final color = _densityToColor(normalized);
        final paint = Paint()..color = color;
        
        canvas.drawRect(
          Rect.fromLTWH(
            c * gridSize,
            r * gridSize,
            gridSize,
            gridSize,
          ),
          paint,
        );
      }
    }
  }

  Color _densityToColor(double normalized) {
    // Blue -> Cyan -> Green -> Yellow -> Orange -> Red
    if (normalized < 0.2) {
      return Color.lerp(AppTheme.infoCyan.withValues(alpha: 0.1), AppTheme.infoCyan.withValues(alpha: 0.3), normalized / 0.2)!;
    } else if (normalized < 0.4) {
      return Color.lerp(AppTheme.infoCyan.withValues(alpha: 0.3), AppTheme.successGreen.withValues(alpha: 0.4), (normalized - 0.2) / 0.2)!;
    } else if (normalized < 0.6) {
      return Color.lerp(AppTheme.successGreen.withValues(alpha: 0.4), AppTheme.warningAmber.withValues(alpha: 0.5), (normalized - 0.4) / 0.2)!;
    } else if (normalized < 0.8) {
      return Color.lerp(AppTheme.warningAmber.withValues(alpha: 0.5), AppTheme.errorRed.withValues(alpha: 0.5), (normalized - 0.6) / 0.2)!;
    } else {
      return Color.lerp(AppTheme.errorRed.withValues(alpha: 0.5), AppTheme.errorRed.withValues(alpha: 0.8), (normalized - 0.8) / 0.2)!;
    }
  }

  Offset _latLngToScreen(LatLng latLng, Size size) {
    final x = (latLng.longitude - center.longitude) * size.width / 10 * zoom + size.width / 2;
    final y = (center.latitude - latLng.latitude) * size.height / 10 * zoom + size.height / 2;
    return Offset(x, y);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is _HeatmapPainter &&
        oldDelegate.events != events &&
        oldDelegate.zoom != zoom &&
        oldDelegate.center != center;
  }
}