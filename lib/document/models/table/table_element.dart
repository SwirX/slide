import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/table/table_cell.dart';
import 'package:slide/document/models/table/table_grid.dart';

/// A table on a slide.
///
/// [rows] is row-major and always rectangular: `rows.length == grid.rowCount`
/// and every inner list has `grid.columnCount` entries. Irregular input is
/// normalized by [normalized] rather than rejected, because a real-world deck
/// with a malformed grid should still open.
class TableElement extends Element {
  final TableGrid grid;
  final List<List<TableCell>> rows;

  /// Style flags from OOXML; the full table-style part is not read, so explicit
  /// cell formatting always wins over these.
  final bool firstRow;
  final bool bandRow;

  TableElement({
    required super.id,
    required this.grid,
    required this.rows,
    this.firstRow = false,
    this.bandRow = false,
    super.boundingBox = const [50, 50, 600, 300],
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
  }) : super(type: ElementType.table);

  /// An empty table of the requested shape.
  factory TableElement.empty({
    required String id,
    required int columnCount,
    required int rowCount,
    List<double> boundingBox = const [50, 50, 600, 300],
  }) =>
      TableElement(
        id: id,
        grid: TableGrid.uniform(
          columnCount: columnCount,
          rowCount: rowCount,
        ),
        rows: List.generate(
          rowCount,
          (_) => List.generate(columnCount, (_) => const TableCell()),
        ),
        boundingBox: boundingBox,
      );

  int get columnCount => grid.columnCount;

  int get rowCount => grid.rowCount;

  bool get isRectangular =>
      rows.length == grid.rowCount &&
      rows.every((row) => row.length == grid.columnCount);

  TableCell? cellAt(int row, int column) {
    if (row < 0 || row >= rows.length) return null;
    final cells = rows[row];
    if (column < 0 || column >= cells.length) return null;
    return cells[column];
  }

  /// Cells that should actually be painted, skipping merge continuations.
  Iterable<({int row, int column, TableCell cell})> get paintableCells sync* {
    for (var row = 0; row < rows.length; row++) {
      for (var column = 0; column < rows[row].length; column++) {
        final cell = rows[row][column];
        if (cell.isMergeContinuation) continue;
        yield (row: row, column: column, cell: cell);
      }
    }
  }

  /// Pads short rows and trims long ones so the table is rectangular, and grows
  /// the grid when the cell data implies more columns or rows than it declares.
  TableElement normalized() {
    final impliedColumns = rows.fold<int>(
      grid.columnCount,
      (widest, row) => row.length > widest ? row.length : widest,
    );
    final impliedRows = rows.length > grid.rowCount ? rows.length : grid.rowCount;

    if (impliedColumns == grid.columnCount &&
        impliedRows == grid.rowCount &&
        isRectangular) {
      return this;
    }

    final columns = [
      ...grid.columns,
      for (var index = grid.columnCount; index < impliedColumns; index++)
        const GridCol(),
    ];
    final gridRows = [
      ...grid.rows,
      for (var index = grid.rowCount; index < impliedRows; index++)
        const GridRow(),
    ];

    final rectangular = <List<TableCell>>[];
    for (var rowIndex = 0; rowIndex < impliedRows; rowIndex++) {
      final source = rowIndex < rows.length ? rows[rowIndex] : const <TableCell>[];
      rectangular.add([
        for (var column = 0; column < impliedColumns; column++)
          column < source.length ? source[column] : const TableCell(),
      ]);
    }

    return copyWith(
      grid: TableGrid(columns: columns, rows: gridRows),
      rows: rectangular,
    );
  }

  /// Marks the cells covered by the anchor at [row], [column] as continuations.
  ///
  /// Called after setting a span so the two representations stay consistent.
  TableElement withMergeMarkers() {
    final updated = [
      for (final row in rows) [...row],
    ];

    for (var row = 0; row < updated.length; row++) {
      for (var column = 0; column < updated[row].length; column++) {
        final anchor = updated[row][column];
        if (anchor.isMergeContinuation || !anchor.spansMultipleCells) continue;

        for (var dr = 0; dr < anchor.rowSpan; dr++) {
          for (var dc = 0; dc < anchor.gridSpan; dc++) {
            if (dr == 0 && dc == 0) continue;
            final targetRow = row + dr;
            final targetColumn = column + dc;
            if (targetRow >= updated.length) continue;
            if (targetColumn >= updated[targetRow].length) continue;
            updated[targetRow][targetColumn] =
                updated[targetRow][targetColumn].copyWith(
              vMerge: dr > 0 ? row : null,
              hMerge: dc > 0 ? column : null,
              textRuns: const [],
            );
          }
        }
      }
    }

    return copyWith(rows: updated);
  }

  TableElement copyWith({
    TableGrid? grid,
    List<List<TableCell>>? rows,
    bool? firstRow,
    bool? bandRow,
    List<double>? boundingBox,
    double? rotation,
    double? opacity,
    String? name,
  }) =>
      TableElement(
        id: id,
        grid: grid ?? this.grid,
        rows: rows ?? this.rows,
        firstRow: firstRow ?? this.firstRow,
        bandRow: bandRow ?? this.bandRow,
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
        'grid': grid.toJson(),
        'cells': [
          for (final row in rows) [for (final cell in row) cell.toJson()],
        ],
        if (firstRow) 'fr': true,
        if (bandRow) 'br': true,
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

  factory TableElement.fromJson(Map<String, dynamic> json) {
    final v2 = Element.readV2Fields(json);
    return TableElement(
      id: json['id'] as String,
      grid: json['grid'] is Map
          ? TableGrid.fromJson(Map<String, dynamic>.from(json['grid'] as Map))
          : const TableGrid(),
      rows: [
        for (final row in (json['cells'] as List?) ?? const [])
          [
            for (final cell in (row as List))
              TableCell.fromJson(Map<String, dynamic>.from(cell as Map)),
          ],
      ],
      firstRow: json['fr'] as bool? ?? false,
      bandRow: json['br'] as bool? ?? false,
      boundingBox: Element.readBoundingBox(json['boundingBox'], const [50.0, 50.0, 600.0, 300.0]),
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
    ).normalized();
  }
}
