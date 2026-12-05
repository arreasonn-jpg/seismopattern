import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/api_service.dart';

/// Displays observed USGS ComCat events, separately from model-derived
/// historical features. Charts are built only from returned event records.
class SeismicCatalogPanel extends StatefulWidget {
  final double lat;
  final double lon;

  const SeismicCatalogPanel({
    super.key,
    required this.lat,
    required this.lon,
  });

  @override
  State<SeismicCatalogPanel> createState() => _SeismicCatalogPanelState();
}

class _SeismicCatalogPanelState extends State<SeismicCatalogPanel> {
  final ApiService _api = ApiService();
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _data;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _api.fetchCatalog(
        lat: widget.lat,
        lon: widget.lon,
      );
      if (!mounted) return;
      setState(() {
        _data = result;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rawEvents = _data?['events'];
    final events = rawEvents is List
        ? rawEvents
            .whereType<Map>()
            .map((event) => Map<String, dynamic>.from(event))
            .toList()
        : <Map<String, dynamic>>[];
    final query = (_data?['query'] as Map?)?.cast<String, dynamic>() ?? {};
    final eventCount = _data?['event_count']?.toString() ?? '0';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.scatter_plot_outlined),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ham deprem kataloğu · zaman serisi',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'USGS kataloğunu yenile',
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            Text(
              'Seçilen koordinat çevresindeki gözlenmiş USGS ComCat olayları. Model skoru veya sentetik veri değildir.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            if (_data == null && !_loading && _error == null)
              OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.query_stats),
                label: const Text('Ham deprem kataloğunu getir'),
              ),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null) ...[
              Text(
                'Katalog alınamadı: $_error',
                style: TextStyle(color: theme.colorScheme.error),
              ),
              TextButton(onPressed: _load, child: const Text('Tekrar dene')),
            ],
            if (_data != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _CatalogMetric(label: 'Olay sayısı', value: eventCount),
                  _CatalogMetric(
                    label: 'Minimum büyüklük',
                    value: query['min_magnitude']?.toString() ?? '—',
                  ),
                  _CatalogMetric(
                    label: 'Yarıçap',
                    value: query['radius_km'] == null
                        ? '—'
                        : '${query['radius_km']} km',
                  ),
                ],
              ),
              if (_data?['truncated'] == true) ...[
                const SizedBox(height: 8),
                Text(
                  'USGS yanıtı istek sınırına ulaştı. Daha uzun dönem veya daha geniş alan için kayıtlar eksik olabilir.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _CatalogChart(
                title: 'Büyüklük – zaman dağılımı',
                events: events,
                type: _CatalogChartType.magnitudeTime,
                color: theme.colorScheme.primary,
                gridColor: theme.colorScheme.outlineVariant,
                textColor: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 14),
              _CatalogChart(
                title: 'Aylık olay sayısı',
                events: events,
                type: _CatalogChartType.monthlyRate,
                color: theme.colorScheme.tertiary,
                gridColor: theme.colorScheme.outlineVariant,
                textColor: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 14),
              _CatalogChart(
                title: 'Kümülatif olay sayısı',
                events: events,
                type: _CatalogChartType.cumulative,
                color: theme.colorScheme.secondary,
                gridColor: theme.colorScheme.outlineVariant,
                textColor: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 8),
              Text(
                'Kaynak: ${_data?['source'] ?? 'USGS ComCat'}. Sorgu eşiği (min magnitude), katalog tamlık büyüklüğü Mc ile aynı şey değildir. Algılama kapasitesi ve katalog eksikliği düzeltilmeden olay oranı doğrudan tehlike veya deprem olasılığı olarak yorumlanamaz.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CatalogMetric extends StatelessWidget {
  final String label;
  final String value;

  const _CatalogMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

enum _CatalogChartType { magnitudeTime, monthlyRate, cumulative }

class _CatalogChart extends StatelessWidget {
  final String title;
  final List<Map<String, dynamic>> events;
  final _CatalogChartType type;
  final Color color;
  final Color gridColor;
  final Color textColor;

  const _CatalogChart({
    required this.title,
    required this.events,
    required this.type,
    required this.color,
    required this.gridColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 150,
          width: double.infinity,
          child: CustomPaint(
            painter: _CatalogChartPainter(
              events: events,
              type: type,
              color: color,
              gridColor: gridColor,
              textColor: textColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _CatalogDatum {
  final DateTime time;
  final double? magnitude;

  const _CatalogDatum(this.time, this.magnitude);
}

class _CatalogChartPainter extends CustomPainter {
  final List<Map<String, dynamic>> events;
  final _CatalogChartType type;
  final Color color;
  final Color gridColor;
  final Color textColor;

  const _CatalogChartPainter({
    required this.events,
    required this.type,
    required this.color,
    required this.gridColor,
    required this.textColor,
  });

  List<_CatalogDatum> get _data {
    final result = <_CatalogDatum>[];
    for (final event in events) {
      final time = DateTime.tryParse(event['time']?.toString() ?? '');
      if (time == null) continue;
      final rawMagnitude = event['magnitude'];
      final magnitude = rawMagnitude is num
          ? rawMagnitude.toDouble()
          : double.tryParse(rawMagnitude?.toString() ?? '');
      result.add(_CatalogDatum(time, magnitude));
    }
    result.sort((a, b) => a.time.compareTo(b.time));
    return result;
  }

  void _drawLabel(Canvas canvas, String value, Offset offset, double fontSize) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(color: textColor, fontSize: fontSize),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: 100);
    painter.paint(canvas, offset);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rows = _data;
    final plot = Rect.fromLTRB(
      38,
      8,
      math.max(42.0, size.width - 10).toDouble(),
      math.max(20.0, size.height - 25).toDouble(),
    );
    if (rows.isEmpty || plot.width <= 0 || plot.height <= 0) {
      _drawLabel(canvas, 'Grafik için katalog kaydı yok', const Offset(8, 18), 11);
      return;
    }

    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.55)
      ..strokeWidth = 0.7;
    final axisPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.1;
    final seriesPaint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    for (var i = 0; i <= 3; i++) {
      final y = plot.top + plot.height * i / 3;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
    }
    canvas.drawLine(plot.bottomLeft, plot.bottomRight, axisPaint);
    canvas.drawLine(plot.topLeft, plot.bottomLeft, axisPaint);

    final first = rows.first.time;
    final last = rows.last.time;
    final spanMs = math.max(1, last.difference(first).inMilliseconds).toDouble();
    double xFor(DateTime time) {
      return plot.left +
          (time.difference(first).inMilliseconds / spanMs)
                  .clamp(0.0, 1.0)
                  .toDouble() *
              plot.width;
    }

    _drawLabel(canvas, first.toIso8601String().substring(0, 10),
        Offset(plot.left, plot.bottom + 5), 9);
    final endLabel = last.toIso8601String().substring(0, 10);
    _drawLabel(
      canvas,
      endLabel,
      Offset(math.max(plot.left, plot.right - 78).toDouble(), plot.bottom + 5),
      9,
    );

    if (type == _CatalogChartType.magnitudeTime) {
      final magnitudes = rows
          .map((row) => row.magnitude)
          .whereType<double>()
          .toList();
      if (magnitudes.isEmpty) {
        _drawLabel(canvas, 'Büyüklük bilgisi yok', Offset(plot.left + 6, plot.top + 16), 10);
        return;
      }
      final minMag = magnitudes.reduce((a, b) => a < b ? a : b);
      final maxMag = magnitudes.reduce((a, b) => a > b ? a : b);
      final range = math.max(0.5, maxMag - minMag).toDouble();
      _drawLabel(canvas, maxMag.toStringAsFixed(1), const Offset(2, 6), 9);
      _drawLabel(canvas, minMag.toStringAsFixed(1), Offset(2, plot.bottom - 8), 9);
      final dotPaint = Paint()..color = color.withValues(alpha: 0.85);
      for (final row in rows) {
        final magnitude = row.magnitude;
        if (magnitude == null) continue;
        final x = xFor(row.time);
        final y = plot.bottom -
            ( (magnitude - minMag) / range).clamp(0.0, 1.0).toDouble() *
                plot.height;
        canvas.drawCircle(Offset(x, y), 2.8, dotPaint);
      }
    } else if (type == _CatalogChartType.monthlyRate) {
      const bucketCount = 12;
      final buckets = List<int>.filled(bucketCount, 0);
      for (final row in rows) {
        final fraction =
            row.time.difference(first).inMilliseconds / spanMs;
        final index = (fraction * bucketCount)
            .floor()
            .clamp(0, bucketCount - 1)
            .toInt();
        buckets[index]++;
      }
      final maxCount = math.max(
        1,
        buckets.reduce((a, b) => a > b ? a : b),
      ).toDouble();
      final barPaint = Paint()..color = color.withValues(alpha: 0.78);
      final slot = plot.width / bucketCount;
      for (var i = 0; i < bucketCount; i++) {
        final barHeight = buckets[i] / maxCount * plot.height;
        final rect = Rect.fromLTWH(
          plot.left + i * slot + slot * 0.18,
          plot.bottom - barHeight,
          slot * 0.64,
          barHeight,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(2)),
          barPaint,
        );
      }
      _drawLabel(canvas, '0', const Offset(8, 6), 9);
      _drawLabel(canvas, maxCount.toString(), Offset(8, plot.top + 4), 9);
    } else {
      final path = Path()..moveTo(plot.left, plot.bottom);
      for (var i = 0; i < rows.length; i++) {
        final x = xFor(rows[i].time);
        final y = plot.bottom - ((i + 1) / rows.length) * plot.height;
        path.lineTo(x, y);
      }
      canvas.drawPath(path, seriesPaint);
      canvas.drawCircle(
        Offset(plot.right, plot.top),
        2.5,
        Paint()..color = color,
      );
      _drawLabel(canvas, '0', const Offset(12, 6), 9);
      _drawLabel(canvas, rows.length.toString(), Offset(4, plot.top + 4), 9);
    }
  }

  @override
  bool shouldRepaint(covariant _CatalogChartPainter oldDelegate) {
    return oldDelegate.events != events ||
        oldDelegate.type != type ||
        oldDelegate.color != color ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.textColor != textColor;
  }
}
