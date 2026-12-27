import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/chart/chart_series.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/table/table_cell.dart';
import 'package:slide/document/models/table/table_element.dart';
import 'package:slide/document/models/table/table_grid.dart';
import 'package:slide/document/models/text/paragraph_style.dart';
import 'package:slide/document/models/text/run_style.dart';
import 'package:slide/document/models/text/text_run.dart';
import 'package:slide/document/models/text_element.dart';

/// Where an element sits on the stage. Shared by every add and update path so
/// geometry defaults are identical no matter which tool created the element.
class Placement {
  final double x;
  final double y;
  final double width;
  final double height;

  const Placement({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  factory Placement.from(
    Map<String, dynamic> args, {
    required double fallbackWidth,
    required double fallbackHeight,
    required double stageWidth,
    required double stageHeight,
  }) =>
      Placement(
        x: _num(args['x']) ?? (stageWidth - fallbackWidth) / 2,
        y: _num(args['y']) ?? (stageHeight - fallbackHeight) / 2,
        width: _num(args['width']) ?? fallbackWidth,
        height: _num(args['height']) ?? fallbackHeight,
      );

  List<double> get box => [x, y, width, height];
}

/// Element factory shared by `build_slide` and the single-element add tools.
abstract final class ElementFactory {
  static Element build(Map<String, dynamic> spec, {required Presentation deck}) {
    final type = (spec['type'] as String? ?? 'text').toLowerCase();
    return switch (type) {
      'text' => text(spec, deck),
      'shape' => shape(spec, deck),
      'image' => image(spec, deck),
      'chart' => chart(spec, deck),
      'table' => table(spec, deck),
      _ => throw ArgumentError('Unknown element type "$type"'),
    };
  }

  static TextElement text(Map<String, dynamic> spec, Presentation deck) {
    final place = _place(spec, 640, 60, deck);
    final bold = spec['bold'] == true;
    final italic = spec['italic'] == true;
    final underline = spec['underline'] == true;
    final style = RunStyle(
      fontSize: (_num(spec['fontSize']) ?? 24).round(),
      fontFamily: spec['fontFamily'] as String? ?? 'Inter',
      fontWeight: bold ? 700 : 400,
      italic: italic,
      underline: underline,
      colorHex: spec['colorHex'] as String?,
    );
    return TextElement(
      id: _id('txt'),
      runs: [TextRun(text: spec['text'] as String? ?? '', style: style)],
      paragraphStyle: ParagraphStyle(
        align: _align(spec['align']),
      ),
      verticalAlignment: _vertical(spec['verticalAlignment']),
      boundingBox: place.box,
      rotation: _num(spec['rotation']) ?? 0,
      opacity: _num(spec['opacity']) ?? 1,
      name: spec['name'] as String?,
    );
  }

  static ShapeElement shape(Map<String, dynamic> spec, Presentation deck) {
    final place = _place(spec, 260, 200, deck);
    return ShapeElement(
      id: _id('shp'),
      shapeType: spec['geometry'] as String? ?? 'rect',
      boundingBox: place.box,
      rotation: _num(spec['rotation']) ?? 0,
      opacity: _num(spec['opacity']) ?? 1,
      fillColorHex: (spec['colorHex'] ?? spec['fillColorHex']) as String? ??
          '#2196F3',
      strokeColorHex: spec['strokeColorHex'] as String?,
      strokeWidth: _num(spec['strokeWidth']) ?? 0,
      cornerRadius: _num(spec['cornerRadius']) ?? 0,
      name: spec['name'] as String?,
    );
  }

  static ImageElement image(Map<String, dynamic> spec, Presentation deck) {
    final place = _place(spec, 480, 320, deck);
    return ImageElement(
      id: _id('img'),
      imageUrl: spec['path'] as String? ?? '',
      imageSource: ImageSource.file,
      boundingBox: place.box,
      rotation: _num(spec['rotation']) ?? 0,
      opacity: _num(spec['opacity']) ?? 1,
      name: spec['name'] as String?,
    );
  }

  static ChartElement chart(Map<String, dynamic> spec, Presentation deck) {
    final place = _place(spec, 640, 400, deck);
    return ChartElement(
      id: _id('cht'),
      chartType: chartTypeFrom(spec['chartType']),
      categories: _strings(spec['categories']),
      series: _series(spec['series']),
      showLegend: spec['showLegend'] as bool? ?? spec['series'] != null,
      boundingBox: place.box,
      name: spec['name'] as String?,
    );
  }

  static TableElement table(Map<String, dynamic> spec, Presentation deck) {
    final rawRows = (spec['rows'] as List?) ?? const [];
    final rows = <List<TableCell>>[];
    for (final raw in rawRows) {
      final cells = (raw as List).map((cell) => TableCell.text('$cell')).toList();
      if (cells.isEmpty) continue;
      rows.add(cells);
    }
    if (rows.isEmpty) {
      throw ArgumentError('table requires at least one row of cell text');
    }
    final columns = rows.first.length;
    final place = _place(
      spec,
      columns * 180.0,
      rows.length * 44.0,
      deck,
    );
    return TableElement(
      id: _id('tbl'),
      grid: TableGrid(
        columns: List.generate(columns, (_) => const GridCol()),
        rows: List.generate(rows.length, (_) => const GridRow()),
      ),
      rows: rows,
      firstRow: spec['firstRowIsHeader'] == true,
      bandRow: true,
      boundingBox: place.box,
      name: spec['name'] as String?,
    );
  }

  static ChartType chartTypeFrom(Object? raw) {
    final name = raw?.toString().toLowerCase();
    for (final value in ChartType.values) {
      if (value.name == name) return value;
    }
    return ChartType.column;
  }

  static List<ChartSeries> _series(Object? raw) {
    final source = raw is List ? raw : const [];
    return [
      for (final entry in source)
        if (entry is Map)
          ChartSeries(
            name: entry['name']?.toString() ?? 'Series',
            values: [
              for (final value in (entry['values'] as List? ?? const []))
                if (value is num) value.toDouble(),
            ],
            colorHex: entry['colorHex']?.toString(),
          ),
    ];
  }

  static String _align(Object? raw) => switch (raw?.toString()) {
        'center' => 'center',
        'right' => 'right',
        'justify' => 'justify',
        _ => 'left',
      };

  static String _vertical(Object? raw) => switch (raw?.toString()) {
        'middle' => 'middle',
        'bottom' => 'bottom',
        _ => 'top',
      };

  static Placement _place(
    Map<String, dynamic> spec,
    double width,
    double height,
    Presentation deck,
  ) =>
      Placement.from(
        spec,
        fallbackWidth: width,
        fallbackHeight: height,
        stageWidth: deck.slideSize.width,
        stageHeight: deck.slideSize.height,
      );

  static String _id(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
}

double? _num(Object? value) => value is num ? value.toDouble() : null;

List<String> _strings(Object? value) => [
      for (final entry in value is List ? value : const []) entry.toString(),
    ];

/// Re-reads an element's JSON into a new instance.
///
/// The models are immutable with `copyWith`, but the setters an agent asks for
/// (text content, run styling, geometry) span several fields per element type.
/// Going through `toJson`/`fromJson` keeps that mapping in one place instead of
/// a type switch that would need updating whenever a field is added.
Element replaceFields(Element original, Map<String, dynamic> patch) {
  final json = Map<String, dynamic>.from(original.toJson());

  final box = List<double>.from(original.boundingBox);
  final width = _num(patch['width']) ?? box[2];
  final height = _num(patch['height']) ?? box[3];
  box[0] = _num(patch['x']) ?? box[0];
  box[1] = _num(patch['y']) ?? box[1];
  box[2] = width;
  box[3] = height;
  json['boundingBox'] = box;

  void put(String key, Object? value) {
    if (value != null) json[key] = value;
  }

  put('rotation', _num(patch['rotation']));
  put('opacity', _num(patch['opacity']));
  put('cornerRadius', _num(patch['cornerRadius']));
  put('strokeColorHex', patch['strokeColorHex']);
  put('strokeWidth', _num(patch['strokeWidth']));
  put('fillColorHex', patch['fillColorHex']);

  if (original is TextElement) {
    // New content first, then styling applied to the new text: restyling the
    // original runs would silently restore the previous wording.
    final replacement = patch['text']?.toString();
    final styledRuns = _restyleRuns(
      replacement == null
          ? original.runs
          : [TextRun(text: replacement, style: _baseStyle(original.runs))],
      patch,
    );
    if (styledRuns != null) json['runs'] = styledRuns;

    final align = patch['align']?.toString();
    if (align != null) {
      json['paragraphStyle'] = {...original.paragraphStyle.toJson(), 'align': align};
    }
    final vertical = patch['verticalAlignment']?.toString();
    if (vertical != null) json['verticalAlignment'] = vertical;
  }

  return Element.fromJson(json);
}

/// Style inherited by rewritten text: the first run's, or the default when the
/// element somehow holds none.
RunStyle _baseStyle(List<TextRun> runs) =>
    runs.isEmpty ? const RunStyle() : runs.first.style;

/// Returns null when the patch asks for no styling change, so the caller can
/// leave the runs untouched instead of rebuilding them identically.
List<Map<String, dynamic>>? _restyleRuns(
  List<TextRun> runs,
  Map<String, dynamic> patch,
) {
  final size = _num(patch['fontSize'])?.round();
  final family = patch['fontFamily'] as String?;
  final bold = patch['bold'] as bool?;
  final italic = patch['italic'] as bool?;
  final underline = patch['underline'] as bool?;
  final color = patch['colorHex'] as String?;
  if (size == null &&
      family == null &&
      bold == null &&
      italic == null &&
      underline == null &&
      color == null) {
    return null;
  }
  return [
    for (final run in runs)
      TextRun(
        text: run.text,
        style: run.style.copyWith(
          fontSize: size,
          fontFamily: family,
          fontWeight: bold == null ? null : (bold ? 700 : 400),
          italic: italic,
          underline: underline,
          colorHex: color,
        ),
      ).toJson(),
  ];
}