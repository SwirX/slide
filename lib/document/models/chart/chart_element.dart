import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/chart/chart_series.dart';
import 'package:slide/document/models/element.dart';

enum ChartType {
  /// Horizontal bars: OOXML `barDir="bar"`.
  bar,

  /// Vertical bars: OOXML `barDir="col"`.
  column,
  line,
  pie,
  doughnut,
  area,
  scatter;

  bool get isCircular => this == pie || this == doughnut;

  bool get isCartesian => !isCircular;

  /// Circular charts render only the first series.
  bool get supportsMultipleSeries => !isCircular;

  String get label => switch (this) {
        bar => 'Bar',
        column => 'Column',
        line => 'Line',
        pie => 'Pie',
        doughnut => 'Doughnut',
        area => 'Area',
        scatter => 'Scatter',
      };

  static ChartType fromName(String? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return ChartType.column;
  }
}

/// A data-bound chart.
///
/// Values live in the model rather than in a rasterized snapshot, so editing a
/// series repaints natively. The embedded workbook OOXML ships alongside the
/// chart is ignored: `c:numCache` is the source of truth.
class ChartElement extends Element {
  static const String legendTop = 't';
  static const String legendBottom = 'b';
  static const String legendLeft = 'l';
  static const String legendRight = 'r';
  static const String legendTopRight = 'tr';

  static const Set<String> legendPositions = {
    legendTop,
    legendBottom,
    legendLeft,
    legendRight,
    legendTopRight,
  };

  final ChartType chartType;
  final List<String> categories;
  final List<ChartSeries> series;
  final bool showLegend;
  final String legendPos;
  final bool showValueLabels;

  ChartElement({
    required super.id,
    required this.chartType,
    this.categories = const [],
    this.series = const [],
    this.showLegend = true,
    this.legendPos = legendBottom,
    this.showValueLabels = false,
    super.boundingBox = const [50, 50, 600, 400],
    super.rotation,
    super.cornerRadius,
    super.opacity,
    super.fillColorHex = '#FFFFFF',
    super.strokeColorHex,
    super.strokeWidth,
    super.name,
    super.anchorX,
    super.anchorY,
    super.hyperlink,
    super.effect,
    super.fillOverride,
    super.geometry,
  }) : super(type: ElementType.chart);

  bool get hasData => series.any((entry) => entry.values.isNotEmpty);

  int get seriesCount => series.length;

  /// Longest series length, which is how many category slots the chart needs.
  int get pointCount => series.fold<int>(
        categories.length,
        (widest, entry) => entry.values.length > widest
            ? entry.values.length
            : widest,
      );

  num get maxValue => series.isEmpty
      ? 0
      : series.map((entry) => entry.maxValue).reduce((a, b) => a > b ? a : b);

  num get minValue => series.isEmpty
      ? 0
      : series.map((entry) => entry.minValue).reduce((a, b) => a < b ? a : b);

  /// Category label for [index], synthesising one when the deck supplied fewer
  /// labels than data points.
  String categoryAt(int index) =>
      index < categories.length ? categories[index] : '${index + 1}';

  ChartElement withSeries(List<ChartSeries> replacement) =>
      copyWith(series: replacement);

  ChartElement withSeriesAt(int index, ChartSeries replacement) {
    if (index < 0 || index >= series.length) return this;
    final updated = [...series];
    updated[index] = replacement;
    return copyWith(series: updated);
  }

  ChartElement withAddedSeries(ChartSeries entry) =>
      copyWith(series: [...series, entry]);

  ChartElement withoutSeriesAt(int index) {
    if (index < 0 || index >= series.length) return this;
    final updated = [...series]..removeAt(index);
    return copyWith(series: updated);
  }

  ChartElement withCategories(List<String> replacement) =>
      copyWith(categories: replacement);

  ChartElement copyWith({
    ChartType? chartType,
    List<String>? categories,
    List<ChartSeries>? series,
    bool? showLegend,
    String? legendPos,
    bool? showValueLabels,
    List<double>? boundingBox,
    double? rotation,
    double? opacity,
    String? name,
  }) =>
      ChartElement(
        id: id,
        chartType: chartType ?? this.chartType,
        categories: categories ?? this.categories,
        series: series ?? this.series,
        showLegend: showLegend ?? this.showLegend,
        legendPos: legendPos ?? this.legendPos,
        showValueLabels: showValueLabels ?? this.showValueLabels,
        boundingBox: boundingBox ?? this.boundingBox,
        rotation: rotation ?? this.rotation,
        cornerRadius: cornerRadius,
        opacity: opacity ?? this.opacity,
        fillColorHex: fillColorHex,
        strokeColorHex: strokeColorHex,
        strokeWidth: strokeWidth,
        name: name ?? this.name,
        anchorX: anchorX,
        anchorY: anchorY,
        hyperlink: hyperlink,
        effect: effect,
        fillOverride: fillOverride,
        geometry: geometry,
      );

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'ct': chartType.name,
        'cats': categories,
        'ser': [for (final entry in series) entry.toJson()],
        'leg': showLegend,
        'lp': legendPos,
        if (showValueLabels) 'vl': true,
        'boundingBox': boundingBox,
        'anchorX': anchorX,
        'anchorY': anchorY,
        'rotation': rotation,
        'cornerRadius': cornerRadius,
        'opacity': opacity,
        'fillColorHex': fillColorHex,
        'strokeColorHex': strokeColorHex,
        'strokeWidth': strokeWidth,
        if (name != null) 'name': name,
        ...v2FieldsToJson(),
      };

  factory ChartElement.fromJson(Map<String, dynamic> json) {
    final v2 = Element.readV2Fields(json);
    final rawLegendPos = json['lp'] as String?;
    return ChartElement(
      id: json['id'] as String,
      chartType: ChartType.fromName(json['ct'] as String?),
      categories: [
        for (final category in (json['cats'] as List?) ?? const [])
          category.toString(),
      ],
      series: [
        for (final entry in (json['ser'] as List?) ?? const [])
          ChartSeries.fromJson(Map<String, dynamic>.from(entry as Map)),
      ],
      showLegend: json['leg'] as bool? ?? true,
      legendPos: legendPositions.contains(rawLegendPos)
          ? rawLegendPos!
          : legendBottom,
      showValueLabels: json['vl'] as bool? ?? false,
      boundingBox: Element.readBoundingBox(json['boundingBox'], const [50.0, 50.0, 600.0, 400.0]),
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
      cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 0.0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      fillColorHex: json['fillColorHex'] as String? ?? '#FFFFFF',
      strokeColorHex: json['strokeColorHex'] as String?,
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 0.0,
      name: json['name'] as String?,
      anchorX: (json['anchorX'] as num?)?.toDouble() ?? 0.5,
      anchorY: (json['anchorY'] as num?)?.toDouble() ?? 0.5,
      hyperlink: v2.hyperlink,
      effect: v2.effect,
      fillOverride: v2.fillOverride,
      geometry: v2.geometry,
    );
  }
}
