import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../theme/index.dart';
import '../widgets/index.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _controller;
  bool _testing = false;
  String? _testResult;
  bool _testOk = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: AppConfig.baseUrl);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _testResult = null;
    });

    final url = _controller.text.trim();
    if (url.isEmpty) {
      setState(() {
        _testing = false;
        _testResult = 'URL boş olamaz.';
        _testOk = false;
      });
      return;
    }

    // Geçici olarak deneme URL'sini set et
    final previous = AppConfig.baseUrl;
    await AppConfig.setBaseUrl(url);

    try {
      final api = ApiService();
      final status = await api.fetchStatus();
      setState(() {
        _testResult =
            'Bağlantı başarılı. Sürüm: ${status['version'] ?? 'unknown'}';
        _testOk = true;
        _testing = false;
      });
    } catch (e) {
      // Başarısızsa eski URL'ye dön
      await AppConfig.setBaseUrl(previous);
      _controller.text = AppConfig.baseUrl;
      setState(() {
        _testResult = 'Bağlantı başarısız: $e';
        _testOk = false;
        _testing = false;
      });
    }
  }

  Future<void> _save() async {
    final url = _controller.text.trim();
    if (url.isEmpty) return;
    await AppConfig.setBaseUrl(url);

    if (!mounted) return;
    final app = context.read<AppProvider>();
    await app.loadInitialData();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Backend güncellendi: ${AppConfig.baseUrl}'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    Navigator.of(context).pop();
  }

  Future<void> _reset() async {
    await AppConfig.resetToDefault();
    setState(() {
      _controller.text = AppConfig.baseUrl;
      _testResult = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        children: [
          _buildSectionHeader(context, 'Backend Bağlantısı'),
          const SizedBox(height: AppTheme.spaceMD),
          _buildUrlField(context),
          const SizedBox(height: AppTheme.spaceMD),
          _buildActionButtons(context),
          if (_testResult != null) ...[
            const SizedBox(height: AppTheme.spaceMD),
            _buildTestResultCard(context),
          ],
          const SizedBox(height: AppTheme.spaceXL),
          _buildHelpCard(context),
          const SizedBox(height: AppTheme.spaceMD),
          _buildResetButton(context),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Text(
      title,
      style: theme.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildUrlField(BuildContext context) {
    final theme = Theme.of(context);
    return TextField(
      controller: _controller,
      decoration: InputDecoration(
        labelText: 'Backend URL',
        hintText: 'http://192.168.1.10:5000',
        helperText: 'Örnek: http://192.168.1.10:5000',
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        ),
        filled: true,
        fillColor: theme.colorScheme.surfaceContainerHighest,
      ),
      keyboardType: TextInputType.url,
      autocorrect: false,
      style: theme.textTheme.bodyMedium?.copyWith(
        fontFamily: 'monospace',
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _testing ? null : _testConnection,
            icon: _testing
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.colorScheme.primary,
                    ),
                  )
                : const Icon(Icons.network_check_outlined),
            label: const Text('Test Et'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceMD),
            ),
          ),
        ),
        const SizedBox(width: AppTheme.spaceSM),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Kaydet'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceMD),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTestResultCard(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: _testOk
          ? AppTheme.lowGreen.withValues(alpha: 0.1)
          : AppTheme.criticalRed.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceMD),
        child: Row(
          children: [
            Icon(
              _testOk ? Icons.check_circle_outline : Icons.error_outline,
              color: _testOk ? AppTheme.lowGreen : AppTheme.criticalRed,
            ),
            const SizedBox(width: AppTheme.spaceSM),
            Expanded(
              child: Text(
                _testResult!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: _testOk ? AppTheme.lowGreen : AppTheme.criticalRed,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHelpCard(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.help_outline, color: theme.colorScheme.primary),
                const SizedBox(width: AppTheme.spaceSM),
                Text(
                  'Yardım',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceMD),
            Text(
              'Bilgisayarınızda çalışan Flask backend\'inin adresini girin. '
              'Backend başlatıldığında terminaldeki "Running on http://192.168.x.x:5000" '
              'satırındaki adresi kullanabilirsiniz. Telefonun aynı WiFi ağında '
              'olması gerekir.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppTheme.spaceMD),
            Container(
              padding: const EdgeInsets.all(AppTheme.spaceMD),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppTheme.radiusMD),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.code_outlined,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppTheme.spaceSM),
                  Expanded(
                    child: Text(
                      'Varsayılan: ${AppConfig.defaultBaseUrl}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResetButton(BuildContext context) {
    final theme = Theme.of(context);
    return TextButton.icon(
      onPressed: _reset,
      icon: const Icon(Icons.restore_outlined),
      label: const Text('Varsayılana dön'),
      style: TextButton.styleFrom(
        foregroundColor: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
