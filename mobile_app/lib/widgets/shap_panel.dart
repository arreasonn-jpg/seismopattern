import 'package:flutter/material.dart';
import '../services/api_service.dart';

class ShapPanel extends StatefulWidget {
  const ShapPanel({super.key});

  @override
  State<ShapPanel> createState() => _ShapPanelState();
}

class _ShapPanelState extends State<ShapPanel> {
  final _api = ApiService();
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>>? _features;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _api.fetchShap();
      if (!mounted) return;
      setState(() {
        _features = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 12))),
            TextButton(onPressed: _load, child: const Text('Tekrar')),
          ],
        ),
      );
    }
    final features = _features ?? [];
    if (features.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Text('SHAP verisi yok', style: TextStyle(fontSize: 12, color: Colors.black54)),
      );
    }

    final top10 = features.take(10).toList();
    final maxVal = top10
        .map((e) => (e['mean_abs_shap'] as num?)?.toDouble() ?? 0.0)
        .fold<double>(0.0, (a, b) => a > b ? a : b);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'En etkili 10 ozellik (mean |SHAP|)',
            style: TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          ...top10.map((f) {
            final name = f['feature']?.toString() ?? '-';
            final value = (f['mean_abs_shap'] as num?)?.toDouble() ?? 0.0;
            final pct = maxVal > 0 ? value / maxVal : 0.0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(name, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                      ),
                      Text(value.toStringAsFixed(4), style: const TextStyle(fontSize: 11, color: Colors.black54)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 6,
                      backgroundColor: Colors.grey.withValues(alpha: 0.15),
                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.deepPurple),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.blue.withValues(alpha: 0.15)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 14, color: Colors.blue),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'SHAP degerleri modelin karar verirken hangi ozelliklere ne kadar agirlik verdigini gosterir. Global ozellik onemliligidir; tek bir tahmin icin degil.',
                    style: TextStyle(fontSize: 10, color: Colors.black87),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
