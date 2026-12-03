import 'package:flutter/material.dart';

import '../services/api_service.dart';

/// Omori-Utsu artci sonimleme paneli.
class OmoriPanel extends StatefulWidget {
  final double lat;
  final double lon;
  final String? refDate;
  final double? mainMw;
  final String? mainEventLabel;

  const OmoriPanel({
    super.key,
    required this.lat,
    required this.lon,
    required this.refDate,
    this.mainMw,
    this.mainEventLabel,
  });

  @override
  State<OmoriPanel> createState() => _OmoriPanelState();
}

class _OmoriPanelState extends State<OmoriPanel> {
  final _api = ApiService();
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    if (widget.refDate != null && widget.refDate!.isNotEmpty) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      String ref = widget.refDate!;
      if (RegExp(r'^\d{4}$').hasMatch(ref)) {
        ref = ref + '-01-01';
      }
      final data = await _api.fetchOmori(
        lat: widget.lat,
        lon: widget.lon,
        refDate: ref,
      );
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Color _pDeviationColor(String status) {
    switch (status) {
      case 'slower_decay_than_typical':
        return const Color(0xFFF57C00);
      case 'faster_decay_than_typical':
        return const Color(0xFF388E3C);
      default:
        return const Color(0xFF1976D2);
    }
  }

  String _pDeviationLabel(String status) {
    switch (status) {
      case 'slower_decay_than_typical':
        return 'YAVAS SONIMLEME';
      case 'faster_decay_than_typical':
        return 'HIZLI SONIMLEME';
      default:
        return 'NORMAL';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.refDate == null || widget.refDate!.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.science, color: Colors.deepPurple),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Omori-Utsu Artci Sonimleme',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
                if (_loading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: _load,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Ana sok: ' + (widget.mainEventLabel ?? widget.refDate ?? '') +
                  (widget.mainMw != null
                      ? ' (Mw ' + widget.mainMw!.toStringAsFixed(1) + ')'
                      : ''),
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const Divider(height: 20),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Omori analizi alinamadi',
                  style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                ),
              )
            else if (_loading && _data == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    'MLE fit yapiliyor... (ilk cagri ~15 sn)',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ),
              )
            else if (_data != null)
              _buildContent(_data!)
            else
              const SizedBox.shrink(),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(Map<String, dynamic> data) {
    final ok = data['ok'] == true;

    if (!ok) {
      final reason = data['reason']?.toString() ?? 'bilinmiyor';
      String message;
      switch (reason) {
        case 'insufficient_events':
          final n = data['n_events'] ?? 0;
          final need = data['min_required'] ?? 8;
          message = 'Yetersiz artci verisi (' + n.toString() + ' / ' + need.toString() + ' event). Ana sok cok eski olabilir veya bolgede yeterli izleme yok.';
          break;
        case 'no_event_data':
          message = 'Bolgede ham event verisi bulunamadi.';
          break;
        case 'optimization_error':
          message = 'MLE fit hatasi';
          break;
        default:
          message = 'Analiz basarisiz: ' + reason;
      }
      return Text(
        message,
        style: const TextStyle(fontSize: 12, color: Colors.black54),
      );
    }

    final fit = (data['fit'] as Map?)?.cast<String, dynamic>() ?? {};
    final expected = (data['expected'] as Map?)?.cast<String, dynamic>() ?? {};
    final pDev = (data['p_deviation'] as Map?)?.cast<String, dynamic>() ?? {};

    final p = (fit['p'] as num?)?.toDouble();
    final k = (fit['K'] as num?)?.toDouble();
    final c = (fit['c'] as num?)?.toDouble();
    final nEvents = data['n_events'];

    final pStatus = pDev['status']?.toString() ?? 'normal';
    final pInterpret = pDev['interpretation']?.toString() ?? '';
    final pColor = _pDeviationColor(pStatus);
    final pLabel = _pDeviationLabel(pStatus);

    final next1 = expected['next_1d'];
    final next7 = expected['next_7d'];
    final next30 = expected['next_30d'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: pColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: pColor),
              ),
              child: Text(
                pLabel,
                style: TextStyle(
                  color: pColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              nEvents.toString() + ' artci event',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
        if (pInterpret.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(pInterpret, style: const TextStyle(fontSize: 12)),
        ],
        const SizedBox(height: 12),
        const Text(
          'Sonimleme parametreleri',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(child: _param('p', p?.toStringAsFixed(3) ?? '-')),
            Expanded(child: _param('K', k?.toStringAsFixed(2) ?? '-')),
            Expanded(child: _param('c (gun)', c?.toStringAsFixed(3) ?? '-')),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'Beklenen artci sayilari',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(child: _param('1 gun', next1?.toString() ?? '-')),
            Expanded(child: _param('7 gun', next7?.toString() ?? '-')),
            Expanded(child: _param('30 gun', next30?.toString() ?? '-')),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Fit penceresinin bitisi + N gun icin toplam beklenen event.',
          style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 8),
        ExpansionTile(
          title: const Text(
            'Teknik detaylar (fit + diagnostik)',
            style: TextStyle(fontSize: 12),
          ),
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          children: [
            _kv('log_likelihood', fit['log_likelihood']?.toString() ?? '-'),
            _kv('AIC', fit['aic']?.toString() ?? '-'),
            _kv('BIC', fit['bic']?.toString() ?? '-'),
            _kv('window (gun)', data['window_days']?.toString() ?? '-'),
            _kv('min_mag', data['min_mag']?.toString() ?? '-'),
            _kv('katalog toplam', data['catalog_events_total']?.toString() ?? '-'),
            _kv('p z-score', pDev['z_score']?.toString() ?? '-'),
            _kv('elapsed_sec', data['elapsed_sec']?.toString() ?? '-'),
            _kv('cache', data['cache']?.toString() ?? '-'),
          ],
        ),
      ],
    );
  }

  Widget _param(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
      child: Row(
        children: [
          SizedBox(
            width: 140,
            child: Text(k, style: const TextStyle(fontSize: 11, color: Colors.black54)),
          ),
          Expanded(
            child: Text(v, style: const TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }
}
