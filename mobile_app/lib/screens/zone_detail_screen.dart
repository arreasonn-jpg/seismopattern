import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/zone_model.dart';
import '../providers/app_provider.dart';
import '../theme/index.dart';
import '../widgets/index.dart';

class ZoneDetailScreen extends StatelessWidget {
  final ZoneModel zone;

  const ZoneDetailScreen({super.key, required this.zone});

  /// Zone icin Omori ana sok tarihi (YYYY-MM-DD veya YYYY).
  /// raw['last_major'] varsa onu, yoksa lastMajorYear'i kullan.
  String? _omoriRefDate(ZoneModel z) {
    final rawLastMajor = z.raw['last_major'];
    if (rawLastMajor != null) {
      final s = rawLastMajor.toString().trim();
      if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
    }
    if (z.lastMajorYear != null) return '${z.lastMajorYear}-01-01';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = zone.riskColor;
    final riskLevel = _parseRiskLevel(zone.riskLevelDisplay);

    return Scaffold(
      appBar: AppBar(
        title: Text(zone.displayName),
        backgroundColor: color.withValues(alpha: 0.15),
        foregroundColor: color,
        actions: [
          if (zone.hasCoordinates)
            IconButton(
              icon: Icon(Icons.map_outlined),
              tooltip: 'Haritada göster',
              onPressed: () {
                context.read<AppProvider>().focusOnMap(zone);
                Navigator.of(context).popUntil((r) => r.isFirst);
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.spaceMD),
        children: [
          _buildRiskSummary(context, color, riskLevel),
          if (zone.lat != null && zone.lon != null) ...[
            const SizedBox(height: AppTheme.spaceMD),
            DualRiskPanel(
              key: ValueKey(
                'dr-${zone.name}-${zone.lat!.toStringAsFixed(4)}-${zone.lon!.toStringAsFixed(4)}',
              ),
              lat: zone.lat!,
              lon: zone.lon!,
            ),
            if (_omoriRefDate(zone) != null) ...[
              const SizedBox(height: AppTheme.spaceMD),
              OmoriPanel(
                key: ValueKey(
                  'omori-${zone.name}-${zone.lat!.toStringAsFixed(4)}-${zone.lon!.toStringAsFixed(4)}',
                ),
                lat: zone.lat!,
                lon: zone.lon!,
                refDate: _omoriRefDate(zone),
                mainMw: zone.lastMajorMw,
                mainEventLabel: _omoriRefDate(zone),
              ),
            ],
            const SizedBox(height: AppTheme.spaceMD),
            _buildDebiasedSection(context),
            const SizedBox(height: AppTheme.spaceMD),
            _buildShapSection(context),
            const SizedBox(height: AppTheme.spaceLG),
            Center(
              child: PdfDownloadButton(
                key: ValueKey(
                  'pdf-zone-${zone.name}-${zone.lat!.toStringAsFixed(4)}-${zone.lon!.toStringAsFixed(4)}',
                ),
                lat: zone.lat!,
                lon: zone.lon!,
                autoStart: true,
              ),
            ),
          ],
          const SizedBox(height: AppTheme.spaceLG),
          _buildDisclaimerCard(context),
        ],
      ),
    );
  }

  Widget _buildRiskSummary(BuildContext context, Color color, RiskLevel riskLevel) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                RiskBadge(
                  level: riskLevel,
                  size: RiskBadgeSize.medium,
                  showLabel: true,
                ),
                const SizedBox(width: AppTheme.spaceMD),
                if (zone.riskScore != null)
                  Text(
                    'Segment Risk: ${zone.riskScore!.toStringAsFixed(2)}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceMD),
            _buildInfoGrid(context),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoGrid(BuildContext context) {
    final theme = Theme.of(context);
    final items = <_InfoItem>[];

    if (zone.faultName.isNotEmpty) items.add(_InfoItem('Fay', zone.faultName));
    if (zone.faultType.isNotEmpty) items.add(_InfoItem('Fay tipi', zone.faultType));
    if (zone.tectonicType.isNotEmpty) items.add(_InfoItem('Tektonik', zone.tectonicType));
    if (zone.region.isNotEmpty) items.add(_InfoItem('Bölge', zone.region));
    if (zone.expectedMw.isNotEmpty) items.add(_InfoItem('Beklenen Mw', zone.expectedMw));
    if (zone.populationRisk.isNotEmpty) items.add(_InfoItem('Nüfus riski', zone.populationRisk));
    if (zone.couplingRatio != null) items.add(_InfoItem('Coupling ratio', zone.couplingRatio!.toStringAsFixed(2)));
    if (zone.slipDeficitM != null) items.add(_InfoItem('Slip deficit', '${zone.slipDeficitM!.toStringAsFixed(2)} m'));
    if (zone.lastMajorYear != null || zone.lastMajorMw != null) {
      final parts = <String>[];
      if (zone.lastMajorYear != null) parts.add('${zone.lastMajorYear}');
      if (zone.lastMajorMw != null) parts.add('Mw ${zone.lastMajorMw!.toStringAsFixed(1)}');
      items.add(_InfoItem('Son büyük deprem', parts.join(' - ')));
    }
    items.add(_InfoItem(
      'Konum',
      '${zone.lat?.toStringAsFixed(3) ?? '-'}, ${zone.lon?.toStringAsFixed(3) ?? '-'}',
    ));

    return Column(
      children: items.map((item) => _buildInfoRow(context, item)).toList(),
    );
  }

  Widget _buildInfoRow(BuildContext context, _InfoItem item) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceXS),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              item.key,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              item.value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDebiasedSection(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ExpansionTile(
        leading: Icon(Icons.tune_outlined, color: AppTheme.accentPurple, size: 22),
        title: Text(
          'Debiased Skor (bölge imzası azaltılmış)',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'Magnitude özellikleri çıkarılmış alternatif model',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        tilePadding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceMD),
        childrenPadding: EdgeInsets.zero,
        children: [
          DebiasedPanel(
            key: ValueKey(
              'deb-zone-${zone.name}-${zone.lat!.toStringAsFixed(4)}-${zone.lon!.toStringAsFixed(4)}',
            ),
            lat: zone.lat!,
            lon: zone.lon!,
          ),
        ],
      ),
    );
  }

  Widget _buildShapSection(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ExpansionTile(
        leading: Icon(Icons.insights_outlined, color: AppTheme.infoBlue, size: 22),
        title: Text(
          'Model Açıklaması (SHAP)',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'Modelin en çok ağırlık verdiği özellikler',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        tilePadding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceMD),
        childrenPadding: EdgeInsets.zero,
        children: [
          const ShapPanel(),
        ],
      ),
    );
  }

  Widget _buildDisclaimerCard(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: AppTheme.warningAmber.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceMD),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: AppTheme.warningAmber, size: 20),
            const SizedBox(width: AppTheme.spaceSM),
            Expanded(
              child: Text(
                'Gösterilen skorlar araştırma amaçlı olasılıksal risk göstergeleridir. '
                'Deterministik deprem tahmini veya erken uyarı sistemi değildir.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  RiskLevel _parseRiskLevel(String level) {
    switch (level.toLowerCase()) {
      case 'kritik':
        return RiskLevel.critical;
      case 'yüksek':
        return RiskLevel.high;
      case 'orta':
        return RiskLevel.medium;
      case 'dikkat':
        return RiskLevel.attention;
      default:
        return RiskLevel.unknown;
    }
  }
}

class _InfoItem {
  final String key;
  final String value;
  _InfoItem(this.key, this.value);
}
