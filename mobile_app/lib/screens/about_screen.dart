import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../theme/index.dart';
import '../widgets/index.dart';
import 'settings_screen.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(AppTheme.spaceLG),
      children: [
        _buildAppInfoCard(context),
        const SizedBox(height: AppTheme.spaceLG),
        _buildSettingsCard(context),
        const SizedBox(height: AppTheme.spaceLG),
        _buildDisclaimerCard(context),
        const SizedBox(height: AppTheme.spaceLG),
        _buildTechnicalCard(context),
        const SizedBox(height: AppTheme.spaceLG),
        _buildLinksCard(context),
      ],
    );
  }

  Widget _buildAppInfoCard(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppTheme.spaceMD),
                  decoration: BoxDecoration(
                    gradient: AppTheme.primaryGradient,
                    borderRadius: BorderRadius.circular(AppTheme.radiusLG),
                  ),
                  child: const Icon(
                    Icons.waves_outlined,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(width: AppTheme.spaceMD),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SeismoPattern',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppTheme.spaceXS),
                      Text(
                        'v4.0.0',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceLG),
            Text(
              'Kalibre edilmiş, çok katmanlı, segment ölçekli, '
              'olasılıksal deprem risk izleme ve karar destek sistemi.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsCard(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(AppTheme.spaceSM),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(AppTheme.radiusMD),
          ),
          child: Icon(
            Icons.settings_outlined,
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
        title: Text(
          'Ayarlar',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'Backend URL: ${AppConfig.baseUrl}',
          style: theme.textTheme.bodySmall?.copyWith(
            fontFamily: 'monospace',
          ),
        ),
        trailing: const Icon(Icons.chevron_right_outlined),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SettingsScreen()),
          );
        },
      ),
    );
  }

  Widget _buildDisclaimerCard(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: AppTheme.warningAmber.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: AppTheme.warningAmber),
                const SizedBox(width: AppTheme.spaceSM),
                Text(
                  'Önemli Uyarı',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.warningAmber,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceMD),
            Text(
              'Bu uygulama deterministik deprem tahmini değildir.\n'
              'Bu uygulama resmi erken uyarı sistemi değildir.\n'
              'Gösterilen skorlar yalnızca araştırma amaçlı olasılıksal risk göstergeleridir.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTechnicalCard(BuildContext context) {
    final theme = Theme.of(context);
    final specs = [
      _SpecItem('Backend', 'Flask API (Python)'),
      _SpecItem('Mobil', 'Flutter (Dart)'),
      _SpecItem('Model', 'Two-stage XGBoost + isotonic calibration'),
      _SpecItem('Bootstrap', '150 model ensemble'),
      _SpecItem('Watchlist', '59 zone'),
      _SpecItem('Veri Kaynakları', 'USGS, GCMT, GPS, Fault DB'),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Teknik Özellikler',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppTheme.spaceMD),
            ...specs.map((spec) => _buildSpecRow(context, spec)).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildSpecRow(BuildContext context, _SpecItem spec) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceXS),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              spec.label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              spec.value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinksCard(BuildContext context) {
    final theme = Theme.of(context);
    final links = [
      _LinkItem(
        'GitLab Repository',
        'https://gitlab.com/erdem.esa.71/seismopattern',
        Icons.code_outlined,
      ),
      _LinkItem(
        'Canlı Demo',
        'https://seismopattern.onrender.com/',
        Icons.web_outlined,
      ),
      _LinkItem(
        'USGS Earthquake Data',
        'https://earthquake.usgs.gov/',
        Icons.public_outlined,
      ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bağlantılar',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppTheme.spaceMD),
            ...links.map((link) => _buildLinkTile(context, link)).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildLinkTile(BuildContext context, _LinkItem link) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        padding: const EdgeInsets.all(AppTheme.spaceSM),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        ),
        child: Icon(
          link.icon,
          color: theme.colorScheme.primary,
          size: 20,
        ),
      ),
      title: Text(
        link.title,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        link.url,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontFamily: 'monospace',
        ),
      ),
      trailing: const Icon(Icons.open_in_new_outlined, size: 18),
      onTap: () async {
        final uri = Uri.parse(link.url);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
    );
  }
}

class _SpecItem {
  final String label;
  final String value;
  _SpecItem(this.label, this.value);
}

class _LinkItem {
  final String title;
  final String url;
  final IconData icon;
  _LinkItem(this.title, this.url, this.icon);
}
