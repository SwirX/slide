import 'package:slide/document/models/paint/fill_model.dart';
import 'package:slide/document/models/table/table_cell.dart';
import 'package:slide/document/models/table/table_element.dart';
import 'package:slide/ooxml/src/export/sp_pr_writer.dart';
import 'package:slide/ooxml/src/export/text_writer.dart';
import 'package:slide/ooxml/src/export/xml_writer.dart';

/// Emits an `<a:tbl>` inside a `p:graphicFrame`.
String tableXml(TableElement table) {
  final gridXml = table.grid.columns
      .map((col) => el('a:gridCol', attrs: {'w': emu(col.width)}))
      .toList();
  final rowsXml = _rows(table);
  return el('a:tbl', children: [
    el('a:tblPr', attrs: {
      if (table.firstRow) 'firstRow': '1',
      if (table.bandRow) 'bandRow': '1',
    }),
    el('a:tblGrid', children: gridXml),
    ...rowsXml,
  ]);
}

List<String> _rows(TableElement table) {
  return List.generate(table.rows.length, (rowIndex) {
    final row = table.rows[rowIndex];
    final cells = row.map((cell) => _cell(cell)).toList();
    final rowHeight = table.grid.rows[rowIndex].height;
    return el('a:tr', attrs: {
      if (rowHeight != null) 'h': emu(rowHeight),
    }, children: cells);
  });
}

String _cell(TableCell cell) {
  final textBody = txBody(cell.textRuns, cell.paragraphStyle);
  final tcPr = _cellPr(cell);
  return el('a:tc', children: [
    textBody,
    tcPr,
  ]);
}

String _cellPr(TableCell cell) {
  final children = <String>[];

  // Background fill.
  if (cell.fill != null) {
    children.add(fillXml(cell.fill, _fillHex(cell.fill!)));
  }

  // Borders.
  final borders = cell.borders;
  if (borders != null && !borders.isEmpty) {
    for (final edge in [borders.top, borders.bottom, borders.left, borders.right]) {
      final side = edge != null ? borderXml(edge) : '<a:ln><a:noFill/></a:ln>';
      children.add(side);
    }
  }

  final attrs = <String, String>{
    if (cell.gridSpan > 1) 'gridSpan': cell.gridSpan.toString(),
    if (cell.vMerge != null) 'vMerge': cell.vMerge.toString(),
    if (cell.hMerge != null) 'hMerge': cell.hMerge.toString(),
  };
  return el('a:tcPr', attrs: attrs, children: children);
}

String _fillHex(FillModel fill) {
  if (fill is SolidFill) return fill.colorHex;
  if (fill is GradientFill && fill.stops.isNotEmpty) {
    return fill.stops.first.colorHex;
  }
  return '#FFFFFF';
}

String borderXml(BorderStyle border) {
  return el('a:ln', attrs: {
    'w': emu(border.width),
  }, children: [
    solidFill(border.colorHex),
  ]);
}
