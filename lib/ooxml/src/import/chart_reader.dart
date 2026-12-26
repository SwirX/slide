import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/chart/chart_series.dart';
import 'package:slide/ooxml/src/import/import_result.dart';
import 'package:slide/ooxml/src/package/pptx_package.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';
import 'package:slide/ooxml/src/theme/theme_resolver.dart';
import 'package:xml/xml.dart';

/// Reads a chart part (`c:chart`) into a data-bound ChartElement.
///
/// Charts carry two representations: an embedded xlsx workbook and a cached
/// copy of the plotted values inside the chart XML (`c:numCache`, `c:strCache`).
/// The cache is read; the workbook is ignored. The cache is what PowerPoint
/// renders from when the workbook is unavailable, so it is the reliable source
/// and keeps the importer free of a spreadsheet parser.
class ChartReader {
  const ChartReader(this._theme);

  final ThemeResolver _theme;

  /// Reads the chart referenced by a graphic frame's chart relationship.
  ///
  /// Returns null when the chart part is missing or holds no plot, letting the
  /// caller fall back to a rasterized image.
  ChartElement? read(
    PptxPackage package, {
    required String chartPartName,
    required String id,
    required List<double> boundingBox,
    required ImportReport report,
  }) {
    if (!package.hasPart(chartPartName)) return null;

    final document = package.readPartAsXml(chartPartName);
    final chart = document.rootElement.descend('chart');
    final plotArea = chart?.childNamed('plotArea');
    if (plotArea == null) return null;

    final typed = _findPlot(plotArea);
    if (typed == null) {
      report.degraded(
        'chart.unsupportedType',
        'a chart type outside the supported seven was not imported',
        elementId: id,
      );
      return null;
    }

    final series = <ChartSeries>[];
    List<String> categories = const [];

    for (final ser in typed.element.childrenNamed('ser')) {
      final name = _seriesName(ser);
      final values = _numCache(ser.childNamed('val'));
      final cats = _strCache(ser.childNamed('cat'));
      final color = _seriesColor(ser);

      if (cats.isNotEmpty && cats.length >= categories.length) {
        categories = cats;
      }
      series.add(ChartSeries(name: name, values: values, colorHex: color));
    }

    if (series.isEmpty) return null;

    final legend = chart!.childNamed('legend');
    final showLegend = legend != null;
    final legendPos = _legendPosition(legend);

    return ChartElement(
      id: id,
      chartType: typed.type,
      categories: categories,
      series: series,
      showLegend: showLegend,
      legendPos: legendPos,
      showValueLabels: _hasDataLabels(typed.element),
      boundingBox: boundingBox,
    );
  }

  /// Finds the typed plot element and maps it to a ChartType.
  ({XmlElement element, ChartType type})? _findPlot(XmlElement plotArea) {
    for (final child in plotArea.childElements) {
      final type = switch (child.name.local) {
        'barChart' => _barDirection(child),
        'lineChart' => ChartType.line,
        'pieChart' => ChartType.pie,
        'doughnutChart' => ChartType.doughnut,
        'areaChart' => ChartType.area,
        'scatterChart' => ChartType.scatter,
        _ => null,
      };
      if (type != null) return (element: child, type: type);
    }
    return null;
  }

  ChartType _barDirection(XmlElement barChart) {
    final dir = barChart.childNamed('barDir')?.attr('val');
    return dir == 'bar' ? ChartType.bar : ChartType.column;
  }

  String _seriesName(XmlElement ser) {
    final tx = ser.childNamed('tx');
    // A named series caches its name in tx/strRef/strCache; a literal uses v.
    final cached = tx?.descend('strCache')?.descend('v')?.innerText;
    if (cached != null && cached.isNotEmpty) return cached;
    final literal = tx?.descend('v')?.innerText;
    return literal ?? 'Series';
  }

  List<num> _numCache(XmlElement? val) {
    if (val == null) return const [];
    final cache = val.descend('numCache');
    if (cache == null) return const [];
    return _orderedPoints(cache).map((v) => num.tryParse(v) ?? 0).toList();
  }

  List<String> _strCache(XmlElement? cat) {
    if (cat == null) return const [];
    final cache = cat.descend('strCache');
    if (cache == null) {
      // A numeric category axis caches under numCache instead.
      final numCache = cat.descend('numCache');
      if (numCache == null) return const [];
      return _orderedPoints(numCache);
    }
    return _orderedPoints(cache);
  }

  /// Cache points carry an `idx`; a sparse cache must be read in index order,
  /// not document order, or a chart with a skipped point misaligns.
  List<String> _orderedPoints(XmlElement cache) {
    final byIndex = <int, String>{};
    var maxIndex = -1;
    for (final pt in cache.childrenNamed('pt')) {
      final index = pt.intAttr('idx');
      byIndex[index] = pt.childNamed('v')?.innerText ?? '';
      if (index > maxIndex) maxIndex = index;
    }
    return [for (var i = 0; i <= maxIndex; i++) byIndex[i] ?? ''];
  }

  String? _seriesColor(XmlElement ser) {
    final fill = ser.childNamed('spPr')?.childNamed('solidFill');
    return fill == null ? null : _theme.resolveColorContainer(fill);
  }

  String _legendPosition(XmlElement? legend) {
    final pos = legend?.childNamed('legendPos')?.attr('val');
    return switch (pos) {
      't' => ChartElement.legendTop,
      'l' => ChartElement.legendLeft,
      'r' => ChartElement.legendRight,
      'tr' => ChartElement.legendTopRight,
      _ => ChartElement.legendBottom,
    };
  }

  bool _hasDataLabels(XmlElement plot) {
    final dLbls = plot.childNamed('dLbls');
    if (dLbls == null) return false;
    return dLbls.childNamed('showVal')?.attr('val') == '1';
  }
}
