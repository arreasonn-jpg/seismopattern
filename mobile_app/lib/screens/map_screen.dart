import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/zone_model.dart';
import '../providers/app_provider.dart';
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

        return MapView(
          zones: zones,
          selectedZone: _selected,
          onZoneTap: (zone) => setState(() => _selected = zone),
          onZoneSelected: (zone) {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ZoneDetailScreen(zone: zone),
              ),
            );
          },
          onCloseSelection: () => setState(() => _selected = null),
        );
      },
    );
  }
}
