import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../theme/index.dart';

/// Profesyonel harita görünümü - gercek FlutterMap tile tabanli harita.
/// Bolge poligonlari ve olay isaretleri FlutterMap'in native katmanlariyla
/// (PolygonLayer/MarkerLayer) cizilir - dogru Web Mercator hizalamasi.
class MapView extends StatefulWidget {
  final List<MapZone> zones;
  final List<MapEvent> events;
  final List<MapFault> faults;
  final MapZone? selectedZone;
  final MapEvent? selectedEvent;
  final void Function(MapZone)? onZoneTap;
  final void Function(MapEvent)? onEventTap;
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
    this.faults = const [],
    this.selectedZone,
    this.selectedEvent,
    this.onZoneTap,
    this.onEventTap,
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

class _MapViewState extends State<MapView> {
  final MapController _mapController = MapController();
  double _currentZoom = 5.0;
  LatLng _currentCenter = const LatLng(39.0, 35.0); // Turkiye merkezi
  bool _showZones = true;
  bool _showEvents = true;
  bool _showFaults = false;

  @override
  void initState() {
    super.initState();
    _currentZoom = widget.initialZoom;
    _currentCenter = widget.initialCenter ?? const LatLng(39.0, 35.0);
    _showZones = widget.showZones;
    _showEvents = widget.showEvents;
  }

  @override
  void didUpdateWidget(covariant MapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showZones != widget.showZones) {
      _showZones = widget.showZones;
    }
    if (oldWidget.showEvents != widget.showEvents) {
      _showEvents = widget.showEvents;
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Semantics(
      label:
          'Sismik harita, ${widget.zones.length} bolge, ${widget.events.length} olay, ${widget.faults.length} fay segmenti',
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
            _buildBaseMap(context, isDark),
            _buildControlsOverlay(context),
            _buildLegend(context),
            _buildScaleBar(context),
            _buildAttribution(context),
            _buildCoordinatesDisplay(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBaseMap(BuildContext context, bool isDark) {
    final tileUrl = isDark
        ? 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png'
        : 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png';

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
          width: 14,
          height: 14,
          child: GestureDetector(
            onTap: () => widget.onEventTap?.call(e),
            child: Icon(
              Icons.circle,
              color: AppTheme.getMagnitudeColor(e.magnitude),
              size: (e.magnitude - 3.0).clamp(0.0, 5.0) * 2 + 6,
            ),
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
        if (_showZones && zonePolygons.isNotEmpty)
          PolygonLayer(polygons: zonePolygons),
        if (_showFaults && widget.faults.isNotEmpty)
          PolylineLayer(
            polylines: widget.faults
                .where((fault) => fault.points.length >= 2)
                .map((fault) => Polyline(
                      points: fault.points,
                      color: const Color(0xFF7C3AED),
                      strokeWidth: 2.8,
                    ))
                .toList(),
          ),
        if (_showZones) MarkerLayer(markers: zoneMarkers),
        if (_showEvents) MarkerLayer(markers: eventMarkers),
      ],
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
            onPressed: () {
              _currentZoom = (_currentZoom + 1).clamp(2.0, 18.0);
              _mapController.move(_currentCenter, _currentZoom);
            },
            tooltip: 'Yakinlastir',
          ),
          const SizedBox(height: AppTheme.spaceXS),
          _MapControlButton(
            icon: Icons.remove,
            onPressed: () {
              _currentZoom = (_currentZoom - 1).clamp(2.0, 18.0);
              _mapController.move(_currentCenter, _currentZoom);
            },
            tooltip: 'Uzaklastir',
          ),
          const SizedBox(height: AppTheme.spaceXS),
          _MapControlButton(
            icon: Icons.my_location,
            onPressed: _resetView,
            tooltip: 'Varsayilan gorunum',
          ),
          const SizedBox(height: AppTheme.spaceXS),
          _MapControlButton(
            icon: Icons.layers_outlined,
            onPressed: _showLayerOptions,
            tooltip: 'Katman secenekleri',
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
              'Model Öncelik Sınıfları',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppTheme.spaceXS),
            ...RiskLevel.values
                .where((level) => level != RiskLevel.unknown)
                .toList()
                .reversed
                .map((level) {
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
            if (widget.zones.any((zone) => zone.riskLevel == RiskLevel.unknown)) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: const Color(0xFF757575).withValues(alpha: 0.3),
                      border: Border.all(color: const Color(0xFF757575), width: 1.5),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('Veri yok', style: theme.textTheme.labelSmall),
                ],
              ),
            ],
            if (_showEvents) ...[
              const Divider(height: AppTheme.spaceSM),
              Text(
                'Deprem Buyuklugu',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppTheme.spaceXS),
              ..._magnitudeLegendItems(theme),
            ],
            if (_showFaults && widget.faults.isNotEmpty) ...[
              const Divider(height: AppTheme.spaceSM),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 18,
                    height: 3,
                    color: const Color(0xFF7C3AED),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'GEM kaynak fay çizgisi',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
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
              'Mw >= ${mag.toStringAsFixed(1)}',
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
    final kmPerDegree = 111.0;
    final scaleKm =
        (kmPerDegree * 360 / (256 * (1 << _currentZoom.floor()))).round();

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
              '~ $scaleKm km',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttribution(BuildContext context) {
    final theme = Theme.of(context);
    return Positioned(
      bottom: AppTheme.spaceMD + 42,
      right: AppTheme.spaceMD,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(AppTheme.radiusSM),
        ),
        child: Text(
          '© OpenStreetMap contributors · © CARTO',
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 9,
            color: theme.colorScheme.onSurfaceVariant,
          ),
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
          'Lat: ${_currentCenter.latitude.toStringAsFixed(3)}\n'
          'Lon: ${_currentCenter.longitude.toStringAsFixed(3)}',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface,
            fontFamily: 'monospace',
            height: 1.3,
          ),
        ),
      ),
    );
  }

  void _resetView() {
    setState(() {
      _currentZoom = widget.initialZoom;
      _currentCenter = widget.initialCenter ?? const LatLng(39.0, 35.0);
    });
    _mapController.move(_currentCenter, _currentZoom);
  }

  void _showLayerOptions() {
    showModalBottomSheet(
      context: context,
      builder: (context) => _LayerOptionsSheet(
        showZones: _showZones,
        showEvents: _showEvents,
        showFaults: _showFaults,
        faultsAvailable: widget.faults.isNotEmpty,
        onChanged: (zones, events, faults) {
          setState(() {
            _showZones = zones;
            _showEvents = events;
            _showFaults = faults;
          });
        },
      ),
    );
  }

  double _magnitudeToSize(double magnitude) {
    return (magnitude - 3.0) * 3 + 6;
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

/// Katman secenekleri bottom sheet
class _LayerOptionsSheet extends StatelessWidget {
  final bool showZones;
  final bool showEvents;
  final bool showFaults;
  final bool faultsAvailable;
  final void Function(bool, bool, bool) onChanged;

  const _LayerOptionsSheet({
    required this.showZones,
    required this.showEvents,
    required this.showFaults,
    required this.faultsAvailable,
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
            'Harita Katmanlari',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppTheme.spaceMD),
          _LayerTile(
            title: 'Sismik Bolgeler',
            subtitle: 'Risk seviyelerine gore renklendirilmis bolgeler',
            value: showZones,
            onChanged: (v) => onChanged(v, showEvents, showFaults),
            icon: Icons.map_outlined,
          ),
          _LayerTile(
            title: 'Deprem Olaylari',
            subtitle: 'Buyukluge gore boyutlandirilmis olay noktalari',
            value: showEvents,
            onChanged: (v) => onChanged(showZones, v, showFaults),
            icon: Icons.waves_outlined,
          ),
          _LayerTile(
            title: 'GEM aktif fay segmentleri',
            subtitle: faultsAvailable
                ? 'Kaynak katalog geometrileri, isteğe bağlı katman'
                : 'Seçili bölge için geometri yüklenmedi',
            value: showFaults,
            enabled: faultsAvailable,
            onChanged: (v) => onChanged(showZones, showEvents, v),
            icon: Icons.route_outlined,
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
  final bool enabled;

  const _LayerTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.icon,
    this.enabled = true,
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
        onChanged: enabled ? onChanged : null,
        activeColor: theme.colorScheme.primary,
      ),
      onTap: enabled ? () => onChanged(!value) : null,
      contentPadding: EdgeInsets.zero,
    );
  }
}

/// Harita stilleri
enum MapViewStyle { standard, satellite, terrain, dark, light }

/// Bolge verisi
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

/// GEM kaynakli gercek fay cizgisi.
class MapFault {
  final String name;
  final List<LatLng> points;
  final double? distanceKm;
  final String? slipType;
  final String? catalogName;

  const MapFault({
    required this.name,
    required this.points,
    this.distanceKm,
    this.slipType,
    this.catalogName,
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
