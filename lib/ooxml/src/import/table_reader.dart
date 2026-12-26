import 'package:slide/document/models/paint/fill_model.dart';
import 'package:slide/document/models/table/table_cell.dart' show BorderStyle, CellBorders, TableCell;
import 'package:slide/document/models/table/table_element.dart';
import 'package:slide/document/models/table/table_grid.dart';
import 'package:slide/document/models/text/text_run.dart';
import 'package:slide/ooxml/src/import/import_result.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';
import 'package:slide/ooxml/src/theme/theme_resolver.dart';
import 'package:slide/ooxml/src/units/unit_converter.dart';
import 'package:xml/xml.dart';

/// Reads an OOXML `a:tbl` into a TableElement.
///
/// Column widths and row heights stay in EMU, matching the model, because
/// PowerPoint authors them as exact integers and a pixel round-trip would lose
/// column alignment. Spans are read from both representations OOXML writes:
/// gridSpan/rowSpan on the anchor cell, and the hMerge/vMerge continuation
/// flags, so an irregular grid survives.
class TableReader {
  const TableReader(this._theme);

  final ThemeResolver _theme;

  TableElement read(
    XmlElement tbl, {
    required String id,
    required List<double> boundingBox,
    required ImportReport report,
  }) {
    final tblPr = tbl.childNamed('tblPr');
    final firstRow = tblPr?.boolAttr('firstRow') ?? false;
    final bandRow = tblPr?.boolAttr('bandRow') ?? false;

    final grid = _readGrid(tbl);
    final rows = <List<TableCell>>[];

    for (final tr in tbl.childrenNamed('tr')) {
      final cells = <TableCell>[];
      for (final tc in tr.childrenNamed('tc')) {
        cells.add(_readCell(tc, report: report, elementId: id));
      }
      rows.add(cells);
    }

    final table = TableElement(
      id: id,
      grid: grid,
      rows: rows,
      firstRow: firstRow,
      bandRow: bandRow,
      boundingBox: boundingBox,
    );
    // Normalise a ragged grid rather than rejecting it, recording the fix.
    final normalized = table.normalized();
    if (!table.isRectangular) {
      report.degraded(
        'table.irregularGrid',
        'a table with an irregular grid was normalised to a rectangle',
        elementId: id,
      );
    }
    return normalized;
  }

  TableGrid _readGrid(XmlElement tbl) {
    final columns = <GridCol>[];
    final tblGrid = tbl.childNamed('tblGrid');
    if (tblGrid != null) {
      for (final col in tblGrid.childrenNamed('gridCol')) {
        columns.add(GridCol(width: col.doubleAttr('w', fallback: GridCol.defaultWidth)));
      }
    }

    final rows = <GridRow>[];
    for (final tr in tbl.childrenNamed('tr')) {
      final h = tr.attr('h');
      rows.add(GridRow(height: h == null ? null : double.tryParse(h)));
    }

    return TableGrid(columns: columns, rows: rows);
  }

  TableCell _readCell(
    XmlElement tc, {
    required ImportReport report,
    required String elementId,
  }) {
    // Continuation cells carry hMerge/vMerge and no content.
    final hMerge = tc.boolAttr('hMerge');
    final vMerge = tc.boolAttr('vMerge');
    final gridSpan = tc.intAttr('gridSpan', fallback: 1);
    final rowSpan = tc.intAttr('rowSpan', fallback: 1);

    final runs = <TextRun>[];
    final txBody = tc.childNamed('txBody');
    if (txBody != null) {
      // Cells hold simple text; collect run text with no per-run styling beyond
      // what a run declares, which the model's TableCell carries as runs.
      for (final paragraph in txBody.childrenNamed('p')) {
        for (final run in paragraph.childrenNamed('r')) {
          final text = run.childNamed('t')?.innerText ?? '';
          if (text.isNotEmpty) runs.add(TextRun(text: text));
        }
      }
    }

    final tcPr = tc.childNamed('tcPr');
    return TableCell(
      textRuns: runs,
      gridSpan: gridSpan,
      rowSpan: rowSpan,
      hMerge: hMerge ? 0 : null,
      vMerge: vMerge ? 0 : null,
      fill: tcPr == null ? null : _readCellFill(tcPr),
      borders: tcPr == null ? null : _readBorders(tcPr),
    );
  }

  FillModel? _readCellFill(XmlElement tcPr) {
    final solid = tcPr.childNamed('solidFill');
    if (solid == null) return null;
    final hex = _theme.resolveColorContainer(solid);
    return hex == null ? null : SolidFill(colorHex: hex);
  }

  CellBorders? _readBorders(XmlElement tcPr) {
    final top = _border(tcPr.childNamed('lnT'));
    final bottom = _border(tcPr.childNamed('lnB'));
    final left = _border(tcPr.childNamed('lnL'));
    final right = _border(tcPr.childNamed('lnR'));
    if (top == null && bottom == null && left == null && right == null) {
      return null;
    }
    return CellBorders(top: top, bottom: bottom, left: left, right: right);
  }

  BorderStyle? _border(XmlElement? ln) {
    if (ln == null) return null;
    if (ln.childNamed('noFill') != null) return null;
    final fill = ln.childNamed('solidFill');
    final hex = fill == null ? '#000000' : (_theme.resolveColorContainer(fill) ?? '#000000');
    final dash = ln.childNamed('prstDash')?.attr('val') ?? 'solid';
    return BorderStyle(
      width: ln.doubleAttr('w', fallback: UnitConverter.emuPerPoint.toDouble()),
      colorHex: hex,
      dashType: dash,
    );
  }
}
