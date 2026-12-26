import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/chart/chart_series.dart';
import 'package:slide/ooxml/src/export/sp_pr_writer.dart';
import 'package:slide/ooxml/src/export/xml_writer.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';

const _c = Ooxml.chart;

/// Builds a complete `c:chartSpace` XML document for one chart.
String chartPartXml(ChartElement chart) {
  final series = chart.series;
  final categories = chart.categories;
  final isPie = chart.chartType.isCircular;
  final plotXml = _plotArea(chart, series, categories);
  final legend = chart.showLegend
      ? el('c:legend', children: [
          el('c:legendPos', attrs: {'val': chart.legendPos}),
        ])
      : '';
  return xmlHeader() + el('c:chartSpace', attrs: {
    'xmlns:c': _c,
    'xmlns:a': Ooxml.drawingml,
    'xmlns:r': Ooxml.officeDocumentRelationships,
  }, children: [
    el('c:lang', attrs: {'val': 'en-US'}),
    el('c:chart', children: [
      plotXml,
      if (legend.isNotEmpty) legend,
      if (!isPie) el('c:plotVisOnly', attrs: {'val': '1'}),
    ]),
  ]);
}

String _plotArea(
  ChartElement chart,
  List<ChartSeries> series,
  List<String> categories,
) {
  final typedPlot = _typedPlot(chart, series, categories);
  return el('c:plotArea', children: [
    '<c:layout/>',
    typedPlot,
    ..._axes(chart),
  ]);
}

String _typedPlot(
  ChartElement chart,
  List<ChartSeries> series,
  List<String> categories,
) {
  switch (chart.chartType) {
    case ChartType.column:
      return _barChart(series, categories, 'col', 'clustered', chart);
    case ChartType.bar:
      return _barChart(series, categories, 'bar', 'clustered', chart);
    case ChartType.line:
      return _lineChart(series, categories, chart);
    case ChartType.pie:
      return _pieChart(series, categories, chart, 'pie');
    case ChartType.doughnut:
      return _pieChart(series, categories, chart, 'doughnut');
    case ChartType.area:
      return _barChart(series, categories, 'col', 'standard', chart);
    case ChartType.scatter:
      return _scatterChart(series, chart);
  }
}

String _barChart(
  List<ChartSeries> series,
  List<String> categories,
  String barDir,
  String grouping,
  ChartElement chart,
) {
  return el('c:barChart', children: [
    el('c:barDir', attrs: {'val': barDir}),
    el('c:grouping', attrs: {'val': grouping}),
    ...List.generate(series.length, (i) => _series(i, series[i], categories,
        isScatter: false)),
    _dLblsIf(chart.showValueLabels),
  ]);
}

String _lineChart(
  List<ChartSeries> series,
  List<String> categories,
  ChartElement chart,
) {
  return el('c:lineChart', children: [
    el('c:grouping', attrs: {'val': 'standard'}),
    ...List.generate(series.length, (i) => _series(i, series[i], categories,
        isScatter: false)),
    _dLblsIf(chart.showValueLabels),
  ]);
}

String _pieChart(
  List<ChartSeries> series,
  List<String> categories,
  ChartElement chart,
  String name,
) {
  return el('c:$name', attrs: {}, children: [
    if (chart.chartType == ChartType.doughnut)
      el('c:varyColors', attrs: {'val': '1'}),
    ...List.generate(series.length, (i) =>
        _series(i, series[i], categories, isScatter: false)),
    _dLblsIf(chart.showValueLabels),
  ]);
}

String _scatterChart(List<ChartSeries> series, ChartElement chart) {
  return el('c:scatterChart', children: [
    el('c:scatterStyle', attrs: {'val': 'marker'}),
    ...List.generate(series.length, (i) =>
        _series(i, series[i], [], isScatter: true)),
    _dLblsIf(chart.showValueLabels),
  ]);
}

String _series(
  int index,
  ChartSeries series,
  List<String> categories, {
  required bool isScatter,
}) {
  final colorXml = series.colorHex != null
      ? el('c:spPr', children: [solidFillXml(series.colorHex!)])
      : '';
  return el('c:ser', children: [
    el('c:idx', attrs: {'val': index.toString()}),
    el('c:order', attrs: {'val': index.toString()}),
    el('c:tx', children: [
      _strRef('Sheet1!${_col(index + 1)}\$1', series.name),
    ]),
    if (!isScatter)
      el('c:cat', children: [
        _strRef(
          'Sheet1!${_col(0)}\$2:${_col(0)}\$${categories.length + 1}',
          '',
          values: categories,
        ),
      ]),
    if (isScatter)
      el('c:xVal', children: [
        _numRefDirect(
          'Sheet1!${_col(0)}\$2:${_col(0)}\$${series.values.length + 1}',
          series.values,
        ),
      ])
    else
      el('c:val', children: [
        _numRefDirect(
          'Sheet1!${_col(index + 1)}\$2:${_col(index + 1)}\$${series.values.length + 1}',
          series.values,
        ),
      ]),
    if (colorXml.isNotEmpty) ...[colorXml],
  ]);
}

String _numRefDirect(String formula, List<num> values) {
  final pts = List.generate(values.length, (i) {
    return el('c:pt', attrs: {'idx': i.toString()}, children: [
      elT('c:v', values[i].toString()),
    ]);
  });
  return el('c:numRef', children: [
    elT('c:f', formula),
    el('c:numCache', children: [
      elT('c:formatCode', 'General'),
      el('c:ptCount', attrs: {'val': values.length.toString()}),
      ...pts,
    ]),
  ]);
}

String _strRef(String formula, String fallbackName, {List<String>? values}) {
  if (values != null) {
    final pts = List.generate(values.length, (i) {
      return el('c:pt', attrs: {'idx': i.toString()}, children: [
        elT('c:v', values[i]),
      ]);
    });
    return el('c:strRef', children: [
      elT('c:f', formula),
      el('c:strCache', children: [
        el('c:ptCount', attrs: {'val': values.length.toString()}),
        ...pts,
      ]),
    ]);
  }
  return el('c:strRef', children: [
    elT('c:f', formula),
    el('c:strCache', children: [
      el('c:ptCount', attrs: {'val': '1'}),
      el('c:pt', attrs: {'idx': '0'}, children: [elT('c:v', fallbackName)]),
    ]),
  ]);
}

String _dLblsIf(bool show) {
  if (!show) return '<c:dLbls><c:showLegendKey val="0"/><c:showVal val="0"/></c:dLbls>';
  return '<c:dLbls><c:showLegendKey val="0"/><c:showVal val="1"/></c:dLbls>';
}

String _col(int index) {
  // 0-indexed column letter: A, B, C, …
  return String.fromCharCode(0x41 + index);
}

List<String> _axes(ChartElement chart) {
  if (chart.chartType.isCircular) return [];
  return [
    el('c:catAx', children: [
      el('c:axId', attrs: {'val': '1'}),
      '<c:scaling><c:orientation val="minMax"/></c:scaling>',
      '<c:delete val="0"/>',
      el('c:axPos', attrs: {'val': 'b'}),
      '<c:crossAx val="2"/>',
    ]),
    el('c:valAx', children: [
      el('c:axId', attrs: {'val': '2'}),
      '<c:scaling><c:orientation val="minMax"/></c:scaling>',
      '<c:delete val="0"/>',
      el('c:axPos', attrs: {'val': 'l'}),
      '<c:crossAx val="1"/>',
    ]),
  ];
}
