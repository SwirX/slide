import 'package:slide/document/models/paint/fill_model.dart';
import 'package:slide/document/models/text/paragraph_style.dart';
import 'package:slide/document/models/text/text_run.dart';

/// One edge of a table cell.
class BorderStyle {
  static const String dashSolid = 'solid';

  /// Width in EMU. Tables keep EMU because PowerPoint authors exact integers
  /// there and a pixel round-trip loses column alignment.
  final double width;
  final String colorHex;
  final String dashType;

  const BorderStyle({
    required this.width,
    required this.colorHex,
    this.dashType = dashSolid,
  });

  Map<String, dynamic> toJson() => {
        'w': width,
        'c': colorHex,
        if (dashType != dashSolid) 'd': dashType,
      };

  factory BorderStyle.fromJson(Map<String, dynamic> json) => BorderStyle(
        width: (json['w'] as num?)?.toDouble() ?? 12700,
        colorHex: json['c'] as String? ?? '#000000',
        dashType: json['d'] as String? ?? dashSolid,
      );

  @override
  bool operator ==(Object other) =>
      other is BorderStyle &&
      other.width == width &&
      other.colorHex == colorHex &&
      other.dashType == dashType;

  @override
  int get hashCode => Object.hash(width, colorHex, dashType);
}

class CellBorders {
  final BorderStyle? top;
  final BorderStyle? bottom;
  final BorderStyle? left;
  final BorderStyle? right;

  const CellBorders({this.top, this.bottom, this.left, this.right});

  /// The same style on all four edges.
  const CellBorders.uniform(BorderStyle style)
      : top = style,
        bottom = style,
        left = style,
        right = style;

  bool get isEmpty =>
      top == null && bottom == null && left == null && right == null;

  Map<String, dynamic> toJson() => {
        if (top != null) 't': top!.toJson(),
        if (bottom != null) 'b': bottom!.toJson(),
        if (left != null) 'l': left!.toJson(),
        if (right != null) 'r': right!.toJson(),
      };

  factory CellBorders.fromJson(Map<String, dynamic> json) => CellBorders(
        top: _edge(json['t']),
        bottom: _edge(json['b']),
        left: _edge(json['l']),
        right: _edge(json['r']),
      );

  static BorderStyle? _edge(Object? source) => source is Map
      ? BorderStyle.fromJson(Map<String, dynamic>.from(source))
      : null;

  @override
  bool operator ==(Object other) =>
      other is CellBorders &&
      other.top == top &&
      other.bottom == bottom &&
      other.left == left &&
      other.right == right;

  @override
  int get hashCode => Object.hash(top, bottom, left, right);
}

/// One table cell.
///
/// Both span representations are stored because PowerPoint writes both:
/// [rowSpan] and [gridSpan] on the anchor cell, [vMerge] and [hMerge] on the
/// continuation cells. Dropping either breaks round-trip for irregular grids.
class TableCell {
  final List<TextRun> textRuns;
  final ParagraphStyle paragraphStyle;
  final int rowSpan;
  final int gridSpan;
  final FillModel? fill;
  final CellBorders? borders;

  /// Row index of the anchor cell when this cell continues a vertical merge.
  final int? vMerge;

  /// Column index of the anchor cell when this cell continues a horizontal
  /// merge.
  final int? hMerge;

  const TableCell({
    this.textRuns = const [],
    this.paragraphStyle = const ParagraphStyle(),
    this.rowSpan = 1,
    this.gridSpan = 1,
    this.fill,
    this.borders,
    this.vMerge,
    this.hMerge,
  });

  /// A cell holding a single unstyled run.
  ///
  /// A factory rather than a generative constructor because the run list is
  /// built from a parameter, which a const initializer cannot do.
  factory TableCell.text(
    String text, {
    ParagraphStyle paragraphStyle = const ParagraphStyle(),
    int rowSpan = 1,
    int gridSpan = 1,
    FillModel? fill,
    CellBorders? borders,
    int? vMerge,
    int? hMerge,
  }) =>
      TableCell(
        textRuns: [TextRun(text: text)],
        paragraphStyle: paragraphStyle,
        rowSpan: rowSpan,
        gridSpan: gridSpan,
        fill: fill,
        borders: borders,
        vMerge: vMerge,
        hMerge: hMerge,
      );

  String get text => TextRun.joinText(textRuns);

  /// True when this cell is absorbed by a neighbour and must not be painted.
  bool get isMergeContinuation => vMerge != null || hMerge != null;

  bool get spansMultipleCells => rowSpan > 1 || gridSpan > 1;

  TableCell copyWith({
    List<TextRun>? textRuns,
    ParagraphStyle? paragraphStyle,
    int? rowSpan,
    int? gridSpan,
    FillModel? fill,
    CellBorders? borders,
    int? vMerge,
    int? hMerge,
    bool clearFill = false,
    bool clearBorders = false,
    bool clearMerge = false,
  }) =>
      TableCell(
        textRuns: textRuns ?? this.textRuns,
        paragraphStyle: paragraphStyle ?? this.paragraphStyle,
        rowSpan: rowSpan ?? this.rowSpan,
        gridSpan: gridSpan ?? this.gridSpan,
        fill: clearFill ? null : (fill ?? this.fill),
        borders: clearBorders ? null : (borders ?? this.borders),
        vMerge: clearMerge ? null : (vMerge ?? this.vMerge),
        hMerge: clearMerge ? null : (hMerge ?? this.hMerge),
      );

  Map<String, dynamic> toJson() => {
        if (textRuns.isNotEmpty)
          'runs': [for (final run in textRuns) run.toJson()],
        if (paragraphStyle != const ParagraphStyle())
          'ps': paragraphStyle.toJson(),
        if (rowSpan != 1) 'rs': rowSpan,
        if (gridSpan != 1) 'gs': gridSpan,
        if (fill != null) 'f': fill!.toJson(),
        if (borders != null && !borders!.isEmpty) 'bd': borders!.toJson(),
        if (vMerge != null) 'vm': vMerge,
        if (hMerge != null) 'hm': hMerge,
      };

  factory TableCell.fromJson(Map<String, dynamic> json) => TableCell(
        textRuns: [
          for (final run in (json['runs'] as List?) ?? const [])
            TextRun.fromJson(Map<String, dynamic>.from(run as Map)),
        ],
        paragraphStyle: json['ps'] is Map
            ? ParagraphStyle.fromJson(
                Map<String, dynamic>.from(json['ps'] as Map))
            : const ParagraphStyle(),
        // Spans below 1 would make layout arithmetic negative.
        rowSpan: ((json['rs'] as num?)?.toInt() ?? 1).clamp(1, 1000),
        gridSpan: ((json['gs'] as num?)?.toInt() ?? 1).clamp(1, 1000),
        fill: json['f'] is Map
            ? FillModel.fromJson(Map<String, dynamic>.from(json['f'] as Map))
            : null,
        borders: json['bd'] is Map
            ? CellBorders.fromJson(Map<String, dynamic>.from(json['bd'] as Map))
            : null,
        vMerge: (json['vm'] as num?)?.toInt(),
        hMerge: (json['hm'] as num?)?.toInt(),
      );
}
