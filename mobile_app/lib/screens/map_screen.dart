import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../models/zone_model.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../theme/index.dart';
import '../widgets/index.dart';
import 'zone_detail_screen.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  ZoneModel? _selected;
  List<MapFault> _faults = [];
  bool _loadingFaults = false;

  Future<void> _loadFaults(ZoneModel zone) async {
    setState(() {
      _loadingFaults = true;
      _faults = [];
    });
    try {
      final result = await ApiService().fetchFaultInfo(
        lat: zone.lat!,
        lon: zone.lon!,
      );
      final rows = result['nearest_faults'];
      final loaded = <MapFault>[];
      if (rows is List) {
        for (final row in rows) {
          if (row is! Map) continue;
          final geometry = row['geometry'];
          final coordinates = geometry is Map ? geometry['coordinates'] : null;
          if (coordinates is! List) continue;
          final points = <LatLng>[];
          for (final coordinate in coordinates) {
            if (coordinate is List &&
                coordinate.length >= 2 &&
                coordinate[0] is num &&
                coordinate[1] is num) {
              points.add(LatLng(
                (coordinate[1] as num).toDouble(),
                (coordinate[0] as num).toDouble(),
              ));
            }
          }
          if (points.length >= 2) {
            loaded.add(MapFault(
              name: row['name']?.toString() ?? 'İsimsiz fay segmenti',
              points: points,
              distanceKm: (row['distance_km'] as num?)?.toDouble(),
              slipType: row['slip_type']?.toString(),
              catalogName: row['catalog_name']?.toString(),
            ));
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _faults = loaded;
        _loadingFaults = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _faults = [];
        _loadingFaults = false;
      });
    }
  }

  void _selectZone(ZoneModel zone) {
    setState(() => _selected = zone);
    _loadFaults(zone);
  }

  MapZone _toMapZone(ZoneModel zone) {
    final center = LatLng(zone.lat!, zone.lon!);
    return MapZone(
      id: zone.id,
      name: zone.displayName,
      center: center,
      // Zone center is a point, not a surveyed boundary. Do not draw
      // fabricated square polygons around it.
      polygon: const [],
      riskScore: zone.riskSortKey,
      riskLevel: _riskLevel(zone.riskLevelDisplay),
      eventCount: (zone.raw['n_events'] as num?)?.toInt() ?? 0,
      maxMagnitude: zone.lastMajorMw,
    );
  }

  RiskLevel _riskLevel(String value) {
    switch (value.toUpperCase()) {
      case 'KRITIK':
        return RiskLevel.critical;
      case 'YUKSEK':
      case 'YÜKSEK':
        return RiskLevel.high;
      case 'ORTA':
        return RiskLevel.medium;
      case 'DIKKAT':
      case 'DİKKAT':
        return RiskLevel.attention;
      default:
        return RiskLevel.unknown;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Consumer<AppProvider>(
      builder: (context, app, _) {
        final zones = app.zones.where((z) => z.hasCoordinates).toList();

        // Focus istegi varsa uygula (Zone Detail -> Haritada goster)
        final focused = app.focusedZone;
        if (focused != null && focused.hasCoordinates) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            setState(() => _selected = focused);
            _loadFaults(focused);
            app.clearFocus();
          });
        }

        if (app.isLoadingZones && zones.isEmpty) {
          return Center(
            child: CircularProgressIndicator(color: theme.colorScheme.primary),
          );
        }

        if (zones.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spaceXL),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.map_outlined,
                    size: 48,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: AppTheme.spaceMD),
                  Text(
                    'Koordinatlı bölge bulunamadı.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppTheme.spaceMD),
                  ElevatedButton.icon(
                    onPressed: app.loadZones,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Yeniden yükle'),
                  ),
                ],
              ),
            ),
          );
        }

        final mapZones = zones.map(_toMapZone).toList();
        final selectedMapZone = _selected == null ? null : _toMapZone(_selected!);

        return Stack(
          children: [
            Positioned.fill(
              child: MapView(
                zones: mapZones,
                faults: _faults,
                selectedZone: selectedMapZone,
                onZoneTap: (mapZone) {
                  _selectZone(zones.firstWhere(
                    (zone) => zone.id == mapZone.id,
                  ));
                },
              ),
            ),
            if (_selected != null)
              Positioned(
                left: AppTheme.spaceMD,
                right: AppTheme.spaceMD,
                bottom: AppTheme.spaceMD,
                child: Card(
                  child: ListTile(
                    title: Text(_selected!.displayName),
                    subtitle: Text(_loadingFaults
                        ? 'Risk: ${_selected!.riskLevelDisplay} · Fay geometrileri yükleniyor…'
                        : 'Risk: ${_selected!.riskLevelDisplay} · GEM fay segmenti: ${_faults.length}'),
                    leading: Icon(Icons.location_on, color: _selected!.riskColor),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Seçimi kapat',
                          onPressed: () => setState(() {
                            _selected = null;
                            _faults = [];
                          }),
                          icon: const Icon(Icons.close),
                        ),
                        IconButton(
                          tooltip: 'Bölge detayı',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ZoneDetailScreen(zone: _selected!),
                            ),
                          ),
                          icon: const Icon(Icons.arrow_forward),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
