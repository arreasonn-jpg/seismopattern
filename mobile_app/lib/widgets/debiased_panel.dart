import 'package:flutter/material.dart';
import '../services/api_service.dart';

class DebiasedPanel extends StatefulWidget {
  final double lat;
  final double lon;
  final double? mainScore; // Karsilastirma icin ana risk skoru

  const DebiasedPanel({
    super.key,
    required this.lat,
    required this.lon,
    this.mainScore,
  });

  @override
  State<DebiasedPanel> createState() => _DebiasedPanelState();
}

class _DebiasedPanelState extends State<DebiasedPanel> {
  final _api = ApiService();
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _data;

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
      final data = await _api.fetchDebiased(lat: widget.lat, lon: widget.lon);
      if (!mounted) return;
      setState(() {
        _data = data;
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

  Color _levelColor(String level) {
    switch (level.toUpperCase()) {
      case 'KRITIK':
        return Colors.red;
      case 'YUKSEK':
        return Colors.deepOrange;
      case 'ORTA':
        return Colors.orange;
      case 'DIKKAT':
        return Colors.amber;
      case 'DUSUK':
        return Colors.green;
      default:
        return Colors.grey;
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
    if (_data == null) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Text('Veri yok', style: TextStyle(fontSize: 12, color: Colors.black54)),
      );
    }

    final score = (_data!['debiased_score'] as num?)?.toDouble() ?? 0.0;
    final level = _data!['debiased_level']?.toString() ?? '-';
    final color = _levelColor(level);
    final mainScore = widget.mainScore;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(level,
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 8),
              Text('${(score * 100).toStringAsFixed(1)}%',
                  style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: score.clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: Colors.grey.withValues(alpha: 0.15),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          if (mainScore != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.deepPurple.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.deepPurple.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Karsilastirma',
                      style: TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniScoreBar(
                          label: 'Ana skor',
                          value: mainScore,
                          color: Colors.blue,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniScoreBar(
                          label: 'Debiased',
                          value: score,
                          color: Colors.deepPurple,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Fark: ${((mainScore - score) * 100).toStringAsFixed(1)} puan',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.orange.withValues(alpha: 0.15)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 14, color: Colors.orange),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Debiased model: magnitude ozellikleri cikarilmis, bolge imzasi azaltilmis. Ana skorla karsilastirildiginda bolgesel yanliligin katkisi gorulur.',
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

class _MiniScoreBar extends StatelessWidget {
  final String label;
  final double value;
  final Color color;

  const _MiniScoreBar({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 10, color: Colors.black54))),
            Text('${(value * 100).toStringAsFixed(0)}%',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 5,
            backgroundColor: Colors.grey.withValues(alpha: 0.15),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
