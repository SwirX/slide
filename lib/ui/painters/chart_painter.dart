import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/chart/chart_element.dart';

/// Paints a data-bound chart. Supports the seven OOXML chart families in
/// [ChartType]: column, bar, line, pie, doughnut, area and scatter.
class ChartPainter extends CustomPainter {
  final ChartElement chart;

  const ChartPainter({required this.chart});

  static const _accentFallback = ['#2196F3', '#4CAF50', '#FF9800', '#9C27B0', '#F44336', '#00BCD4'];

  String _seriesColor(int seriesIndex) {
    if (seriesIndex < chart.series.length) {
      final c = chart.series[seriesIndex].colorHex;
      if (c != null && c.isNotEmpty) return c;
    }
    return _accentFallback[seriesIndex % _accentFallback.length];
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || chart.series.isEmpty) return;
    switch (chart.chartType) {
      case ChartType.column:
        _paintColumn(canvas, size);
      case ChartType.bar:
        _paintBar(canvas, size);
      case ChartType.line:
      case ChartType.area:
        _paintLine(canvas, size, area: chart.chartType == ChartType.area);
      case ChartType.pie:
        _paintPie(canvas, size, donut: false);
      case ChartType.doughnut:
        _paintPie(canvas, size, donut: true);
      case ChartType.scatter:
        _paintScatter(canvas, size);
    }
  }

  // ------------------------------------------------------------------ column/bar

  double _maxValue() {
    double max = 0;
    for (final series in chart.series) {
      for (final v in series.values) {
        if (v.toDouble() > max) max = v.toDouble();
      }
    }
    return max == 0 ? 1 : max;
  }

  void _paintColumn(Canvas canvas, Size size) {
    final padding = 24.0;
    final plotLeft = padding + 30;
    final plotTop = padding;
    final plotW = size.width - padding * 2 - 30;
    final plotH = size.height - padding * 2 - 30;

    final categories = chart.categories;
    final categoriesCount = categories.isNotEmpty ? categories.length : 1;
    final seriesCount = chart.series.length;
    final barGroupW = plotW / categoriesCount;
    final barWidth = barGroupW / (seriesCount + 1);
    final max = _maxValue();

    for (var c = 0; c < categoriesCount; c++) {
      for (var s = 0; s < seriesCount; s++) {
        final value = s < chart.series.length && c < chart.series[s].values.length
            ? chart.series[s].values[c].toDouble()
            : 0.0;
        final barHeight = (value / max) * plotH;
        final barLeft = plotLeft + c * barGroupW + s * barWidth + barWidth / 2;
        final barRect = Rect.fromLTWH(
          barLeft,
          plotTop + plotH - barHeight,
          barWidth * 0.8,
          barHeight,
        );
        final color = parseHexColor(_seriesColor(s));
        canvas.drawRRect(RRect.fromRectAndRadius(barRect, const Radius.circular(2)), Paint()..color = color);
      }
    }
  }

  void _paintBar(Canvas canvas, Size size) {
    final padding = 24.0;
    final plotLeft = padding + 30;
    final plotTop = padding;
    final plotW = size.width - padding * 2 - 30;
    final plotH = size.height - padding * 2 - 30;

    final categories = chart.categories;
    final categoriesCount = categories.isNotEmpty ? categories.length : 1;
    final seriesCount = chart.series.length;
    final rowH = plotH / categoriesCount;
    final max = _maxValue();

    for (var c = 0; c < categoriesCount; c++) {
      for (var s = 0; s < seriesCount; s++) {
        final value = s < chart.series.length && c < chart.series[s].values.length
            ? chart.series[s].values[c].toDouble()
            : 0.0;
        final barW = (value / max) * plotW;
        final barH = rowH / (seriesCount + 1);
        final rect = Rect.fromLTWH(
          plotLeft,
          plotTop + c * rowH + s * barH + barH / 2,
          barW,
          barH * 0.8,
        );
        final color = parseHexColor(_seriesColor(s));
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)), Paint()..color = color);
      }
    }
  }

  // ---------------------------------------------------------- line / area / scatter

  void _paintLine(Canvas canvas, Size size, {required bool area}) {
    final padding = 24.0;
    final plotLeft = padding + 30;
    final plotTop = padding;
    final plotW = size.width - padding * 2 - 30;
    final plotH = size.height - padding * 2 - 30;
    final max = _maxValue();
    final points = chart.series.firstOrNull?.values.length ?? 0;
    if (points < 2) return;

    for (var s = 0; s < chart.series.length; s++) {
      final series = chart.series[s];
      final count = series.values.length;
      if (count < 2) continue;
      final path = Path();
      final firstY = plotTop + plotH - (series.values[0].toDouble() / max) * plotH;
      path.moveTo(plotLeft, firstY);
      for (var i = 1; i < count; i++) {
        final x = plotLeft + (i / (count - 1)) * plotW;
        final y = plotTop + plotH - (series.values[i].toDouble() / max) * plotH;
        path.lineTo(x, y);
      }
      final color = parseHexColor(_seriesColor(s));
      if (area) {
        final fillPath = Path.from(path)
          ..lineTo(plotLeft + plotW, plotTop + plotH)
          ..lineTo(plotLeft, plotTop + plotH)
          ..close();
        canvas.drawPath(fillPath, Paint()..color = color.withValues(alpha: 0.3));
      }
      canvas.drawPath(path, Paint()..color = color..strokeWidth = 2.2..style = PaintingStyle.stroke);
      for (var i = 0; i < count; i++) {
        final x = plotLeft + (i / (count - 1)) * plotW;
        final y = plotTop + plotH - (series.values[i].toDouble() / max) * plotH;
        canvas.drawCircle(Offset(x, y), 3.5, Paint()..color = color);
      }
    }
  }

  void _paintScatter(Canvas canvas, Size size) {
    final padding = 24.0;
    final plotLeft = padding + 30;
    final plotTop = padding;
    final plotW = size.width - padding * 2 - 30;
    final plotH = size.height - padding * 2 - 30;
    final max = _maxValue();
    final series = chart.series.firstOrNull;
    if (series == null || series.values.isEmpty) return;

    final count = series.values.length;
    final color = parseHexColor(_seriesColor(0));
    for (var i = 0; i < count; i++) {
      final x = plotLeft + (i / math.max(count - 1, 1)) * plotW;
      final y = plotTop + plotH - (series.values[i].toDouble() / max) * plotH;
      canvas.drawCircle(Offset(x, y), 4, Paint()..color = color);
    }
  }

  // ------------------------------------------------------------------ pie

  void _paintPie(Canvas canvas, Size size, {required bool donut}) {
    final series = chart.series.firstOrNull;
    if (series == null || series.values.isEmpty) return;
    final cx = size.width / 2;
    final cy = size.height / 2;
    final radius = math.min(size.width, size.height) / 2 - 12;
    final total = series.values.fold<num>(0, (s, v) => s + v);
    if (total == 0) return;

    double start = -math.pi / 2;
    for (var i = 0; i < series.values.length; i++) {
      final sweep = (series.values[i].toDouble() / total) * 2 * math.pi;
      final color = parseHexColor(_seriesColor(i));
      final rect = Rect.fromCircle(center: Offset(cx, cy), radius: radius);
      canvas.drawArc(rect, start, sweep, true, Paint()..color = color);
      start += sweep;
    }
    if (donut) {
      final holeRadius = radius * 0.55;
      canvas.drawCircle(Offset(cx, cy), holeRadius, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant ChartPainter oldDelegate) {
    return oldDelegate.chart.id != chart.id ||
        oldDelegate.chart.chartType != chart.chartType ||
        oldDelegate.chart.series != chart.series ||
        oldDelegate.chart.categories != chart.categories;
  }
}
