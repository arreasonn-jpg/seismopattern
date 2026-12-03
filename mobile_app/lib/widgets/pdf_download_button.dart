import 'dart:async';
import 'package:flutter/material.dart';
import '../services/api_service.dart';

// Web icin dart:html kullan
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

enum _PdfState { idle, starting, polling, ready, error }

// Global state: her lat/lon icin PDF isinin durumu
// Widget dispose olsa bile bu state korunur
final Map<String, _PdfState> _globalPdfStates = <String, _PdfState>{};
final Map<String, Timer?> _globalPdfTimers = <String, Timer?>{};

class PdfDownloadButton extends StatefulWidget {
  final double lat;
  final double lon;
  final String? refDate;
  final bool autoStart;

  const PdfDownloadButton({
    super.key,
    required this.lat,
    required this.lon,
    this.refDate,
    this.autoStart = false,
  });

  @override
  State<PdfDownloadButton> createState() => _PdfDownloadButtonState();
}

class _PdfDownloadButtonState extends State<PdfDownloadButton> {
  final _api = ApiService();
  String? _errorMsg;
  int _checks = 0;

  String get _key =>
      '${widget.lat.toStringAsFixed(4)}|${widget.lon.toStringAsFixed(4)}|${widget.refDate ?? ''}';

  _PdfState get _state => _globalPdfStates[_key] ?? _PdfState.idle;
  set _state(_PdfState v) => _globalPdfStates[_key] = v;

  @override
  void initState() {
    super.initState();

    // Global state'i restore et
    final currentState = _state;

    // Eger polling devam ediyorsa yeni timer baslat
    if (currentState == _PdfState.polling && _globalPdfTimers[_key] == null) {
      _globalPdfTimers[_key] = Timer.periodic(
        const Duration(seconds: 10),
        (_) => _poll(),
      );
    }

    // Auto-start: sadece idle iken tetikle
    if (widget.autoStart && currentState == _PdfState.idle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_state == _PdfState.idle) {
          _start();
        }
      });
    }
  }

  @override
  void dispose() {
    // Timer'i global'de birak, dispose etme
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _state = _PdfState.starting;
      _errorMsg = null;
      _checks = 0;
    });

    try {
      final r = await _api.startPdfGeneration(
        lat: widget.lat,
        lon: widget.lon,
        refDate: widget.refDate,
      );

      if (r['status'] == 'ready') {
        if (mounted) {
          setState(() => _state = _PdfState.ready);
        } else {
          _state = _PdfState.ready;
        }
        _download();
        return;
      }

      if (mounted) {
        setState(() => _state = _PdfState.polling);
      } else {
        _state = _PdfState.polling;
      }

      _globalPdfTimers[_key]?.cancel();
      _globalPdfTimers[_key] = Timer.periodic(
        const Duration(seconds: 10),
        (_) => _poll(),
      );
    } catch (e) {
      _state = _PdfState.error;
      if (mounted) {
        setState(() {
          _errorMsg = e.toString();
        });
      }
    }
  }

  Future<void> _poll() async {
    _checks++;
    if (_checks > 30) {
      _globalPdfTimers[_key]?.cancel();
      _globalPdfTimers[_key] = null;
      _state = _PdfState.error;
      if (mounted) {
        setState(() {
          _errorMsg = 'PDF hazirlanamadi (zaman asimi)';
        });
      }
      return;
    }

    try {
      final r = await _api.getPdfStatus(
        lat: widget.lat,
        lon: widget.lon,
        refDate: widget.refDate,
      );

      if (r['status'] == 'ready') {
        _globalPdfTimers[_key]?.cancel();
        _globalPdfTimers[_key] = null;
        _state = _PdfState.ready;
        if (mounted) {
          setState(() {});
        }
        // Otomatik indirme sadece ilk hazir olusunda
        _download();
      } else if (r['status'] == 'error') {
        _globalPdfTimers[_key]?.cancel();
        _globalPdfTimers[_key] = null;
        _state = _PdfState.error;
        if (mounted) {
          setState(() {
            _errorMsg = r['error'] ?? 'PDF hatasi';
          });
        }
      }
    } catch (_) {}
  }

  void _download() {
    final url = _api.getPdfDownloadUrl(
      lat: widget.lat,
      lon: widget.lon,
      refDate: widget.refDate,
    );

    try {
      final anchor = html.AnchorElement(href: url)
        ..setAttribute('download', 'SeismoPattern_rapor.pdf')
        ..setAttribute('target', '_blank')
        ..click();
      anchor.remove();
    } catch (e) {
      try {
        html.window.open(url, '_blank');
      } catch (_) {}
    }

    // State ready kalsin, idle'a donme
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;

    return switch (state) {
      _PdfState.idle => ElevatedButton.icon(
        onPressed: _start,
        icon: const Icon(Icons.picture_as_pdf),
        label: const Text('PDF Rapor Indir'),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF388bfd),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      ),
      _PdfState.starting || _PdfState.polling => ElevatedButton.icon(
        onPressed: null,
        icon: const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
        ),
        label: Text(
          state == _PdfState.starting
              ? 'PDF baslatiliyor...'
              : 'PDF arka planda hazirlaniyor...',
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF388bfd).withValues(alpha: 0.6),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      ),
      _PdfState.ready => ElevatedButton.icon(
        onPressed: _download,
        icon: const Icon(Icons.download_done),
        label: const Text('PDF Hazir - Indir'),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF3fb950),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      ),
      _PdfState.error => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ElevatedButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.refresh),
            label: const Text('PDF Tekrar Dene'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFf85149),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
          ),
          if (_errorMsg != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _errorMsg!,
                style: const TextStyle(fontSize: 11, color: Colors.red),
              ),
            ),
        ],
      ),
    };
  }
}
