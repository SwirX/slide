import 'package:flutter/material.dart' hide TableCell, Element;
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/paint/fill_model.dart';
import 'package:slide/document/models/table/table_cell.dart';
import 'package:slide/document/models/table/table_element.dart';

/// Renders a TableElement as a Flutter [Table] widget.
class TableView extends StatelessWidget {
  final TableElement table;

  const TableView({super.key, required this.table});

  @override
  Widget build(BuildContext context) {
    final rows = <TableRow>[];
    for (final row in table.rows) {
      final cells = <Widget>[];
      for (final cell in row) {
        cells.add(_cell(cell));
      }
      rows.add(TableRow(children: cells));
    }
    return Table(
      defaultColumnWidth: const FixedColumnWidth(120),
      children: rows,
    );
  }

  Widget _cell(TableCell cell) {
    final fill = cell.fill;
    Color? fillColor;
    if (fill is SolidFill) {
      fillColor = parseHexColor(fill.colorHex).withValues(alpha: fill.alpha);
    }

    final text = cell.textRuns.map((r) => r.text).join();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      color: fillColor,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: Colors.black87,
          fontWeight: cell.textRuns.isNotEmpty && cell.textRuns.first.style.isBold
              ? FontWeight.bold
              : FontWeight.normal,
        ),
      ),
    );
  }
}
