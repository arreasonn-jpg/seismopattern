import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/zone_model.dart';
import '../providers/app_provider.dart';
import '../theme/index.dart';
import '../widgets/index.dart';
import 'zone_detail_screen.dart';
import 'zone_compare_screen.dart';

enum ZoneSortMode { risk, name }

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

class ZonesScreen extends StatefulWidget {
  const ZonesScreen({super.key});

  @override
  State<ZonesScreen> createState() => _ZonesScreenState();
}

class _ZonesScreenState extends State<ZonesScreen> {
  ZoneSortMode _sortMode = ZoneSortMode.risk;
  String _query = '';

  List<ZoneModel> _applyFilter(List<ZoneModel> zones) {
    Iterable<ZoneModel> filtered = zones;

    if (_query.trim().isNotEmpty) {
      final q = _query.trim().toLowerCase();
      filtered = filtered.where((z) {
        return z.displayName.toLowerCase().contains(q) ||
            z.region.toLowerCase().contains(q) ||
            z.faultName.toLowerCase().contains(q) ||
            z.tectonicType.toLowerCase().contains(q) ||
            z.faultType.toLowerCase().contains(q);
      });
    }

    final list = filtered.toList();
    if (_sortMode == ZoneSortMode.risk) {
      list.sort((a, b) => b.riskSortKey.compareTo(a.riskSortKey));
    } else {
      list.sort(
        (a, b) =>
            a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
      );
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Consumer<AppProvider>(
      builder: (context, app, _) {
        if (app.isLoadingZones && app.zones.isEmpty) {
          return Center(
            child: CircularProgressIndicator(color: theme.colorScheme.primary),
          );
        }

        if (app.zonesError != null && app.zones.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spaceXL),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 48,
                    color: AppTheme.errorRed,
                  ),
                  const SizedBox(height: AppTheme.spaceMD),
                  Text(
                    app.zonesError!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppTheme.spaceMD),
                  ElevatedButton.icon(
                    onPressed: app.loadZones,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tekrar dene'),
                  ),
                ],
              ),
            ),
          );
        }

        final visible = _applyFilter(app.zones);

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.spaceMD,
                AppTheme.spaceMD,
                AppTheme.spaceMD,
                AppTheme.spaceXS,
              ),
              child: TextField(
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.search, color: theme.colorScheme.onSurfaceVariant),
                  hintText: 'Bölge / fay / zone ara...',
                  hintStyle: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                    borderSide: BorderSide(color: theme.colorScheme.outline),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                    borderSide: BorderSide(color: theme.colorScheme.outline),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                    borderSide: BorderSide(color: theme.colorScheme.primary, width: 2),
                  ),
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spaceMD,
                    vertical: AppTheme.spaceSM,
                  ),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spaceMD,
                vertical: AppTheme.spaceXS,
              ),
              child: Row(
                children: [
                  Text(
                    '${visible.length} bölge',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: AppTheme.spaceSM),
                  OutlinedButton.icon(
                    onPressed: app.zones.length < 2
                        ? null
                        : () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ZoneCompareScreen(
                                  zones: app.zones,
                                ),
                              ),
                            );
                          },
                    icon: Icon(Icons.compare_arrows, size: 18),
                    label: const Text('Karşılaştır'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.colorScheme.primary,
                      side: BorderSide(color: theme.colorScheme.primary),
                    ),
                  ),
                  const SizedBox(width: AppTheme.spaceSM),
                  const Spacer(),
                  Text(
                    'Sırala: ',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  DropdownButton<ZoneSortMode>(
                    value: _sortMode,
                    isDense: true,
                    underline: const SizedBox(),
                    dropdownColor: theme.colorScheme.surfaceContainerHigh,
                    onChanged: (v) {
                      if (v != null) setState(() => _sortMode = v);
                    },
                    items: const [
                      DropdownMenuItem(
                        value: ZoneSortMode.risk,
                        child: Text('Risk (yüksek → düşük)'),
                      ),
                      DropdownMenuItem(
                        value: ZoneSortMode.name,
                        child: Text('İsim (A → Z)'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: theme.colorScheme.outlineVariant,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: app.loadZones,
                color: theme.colorScheme.primary,
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppTheme.spaceMD),
                  itemCount: visible.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: AppTheme.spaceSM),
                  itemBuilder: (context, index) {
                    final zone = visible[index];
                    return ZoneCard(
                      zoneId: zone.id,
                      zoneName: zone.displayName,
                      riskScore: zone.riskSortKey,
                      riskLevel: _riskLevel(zone.riskLevelDisplay),
                      eventCount: (zone.raw['n_events'] as num?)?.toInt() ?? 0,
                      maxMagnitude: zone.lastMajorMw,
                      latitude: zone.lat,
                      longitude: zone.lon,
                      regionType: zone.tectonicType,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ZoneDetailScreen(zone: zone),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
