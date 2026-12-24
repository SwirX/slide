/// Column width in EMU.
class GridCol {
  static const double defaultWidth = 1828800;

  final double width;

  const GridCol({this.width = defaultWidth});

  Map<String, dynamic> toJson() => {'w': width};

  factory GridCol.fromJson(Map<String, dynamic> json) {
    final width = (json['w'] as num?)?.toDouble() ?? defaultWidth;
    return GridCol(width: width > 0 ? width : defaultWidth);
  }

  @override
  bool operator ==(Object other) => other is GridCol && other.width == width;

  @override
  int get hashCode => width.hashCode;
}

/// Row height in EMU. Null means size to content.
class GridRow {
  final double? height;

  const GridRow({this.height});

  bool get sizesToContent => height == null;

  Map<String, dynamic> toJson() => {if (height != null) 'h': height};

  factory GridRow.fromJson(Map<String, dynamic> json) {
    final height = (json['h'] as num?)?.toDouble();
    return GridRow(height: height != null && height > 0 ? height : null);
  }

  @override
  bool operator ==(Object other) => other is GridRow && other.height == height;

  @override
  int get hashCode => height?.hashCode ?? 0;
}

/// Table column widths and row heights.
class TableGrid {
  final List<GridCol> columns;
  final List<GridRow> rows;

  const TableGrid({this.columns = const [], this.rows = const []});

  /// A uniform grid sized to fill [totalWidth] EMU.
  factory TableGrid.uniform({
    required int columnCount,
    required int rowCount,
    double totalWidth = GridCol.defaultWidth * 4,
    double? rowHeight,
  }) {
    final columnWidth =
        columnCount > 0 ? totalWidth / columnCount : GridCol.defaultWidth;
    return TableGrid(
      columns: List.generate(columnCount, (_) => GridCol(width: columnWidth)),
      rows: List.generate(rowCount, (_) => GridRow(height: rowHeight)),
    );
  }

  int get columnCount => columns.length;

  int get rowCount => rows.length;

  double get totalWidth =>
      columns.fold(0.0, (sum, column) => sum + column.width);

  /// Sum of explicit row heights; rows sizing to content contribute nothing.
  double get explicitHeight =>
      rows.fold(0.0, (sum, row) => sum + (row.height ?? 0.0));

  TableGrid copyWith({List<GridCol>? columns, List<GridRow>? rows}) =>
      TableGrid(columns: columns ?? this.columns, rows: rows ?? this.rows);

  Map<String, dynamic> toJson() => {
        'cols': [for (final column in columns) column.toJson()],
        'rows': [for (final row in rows) row.toJson()],
      };

  factory TableGrid.fromJson(Map<String, dynamic> json) => TableGrid(
        columns: [
          for (final column in (json['cols'] as List?) ?? const [])
            GridCol.fromJson(Map<String, dynamic>.from(column as Map)),
        ],
        rows: [
          for (final row in (json['rows'] as List?) ?? const [])
            GridRow.fromJson(Map<String, dynamic>.from(row as Map)),
        ],
      );
}
