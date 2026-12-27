import 'dart:math' as math;

import 'package:flutter/material.dart' hide TableCell;
import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/chart/chart_series.dart';
import 'package:slide/document/models/deck/slide_size.dart';
import 'package:slide/document/models/table/table_cell.dart';
import 'package:slide/document/models/table/table_element.dart';
import 'package:slide/document/models/table/table_grid.dart';
import 'package:slide/document/models/text/run_style.dart';
import 'package:slide/document/models/text/text_run.dart';
import 'package:slide/document/models/text_element.dart';

/// Ready-made content for freshly inserted charts and tables.
///
/// Inserting an empty chart or a 1x1 table leaves the user staring at a blank
/// frame with nothing to react to. These defaults are small enough to read at a
/// glance and structured enough that "what does a chart hold" is obvious before
/// any data entry.
abstract final class InsertDefaults {
  /// Default categories, labelled so they read as placeholders rather than as
  /// real data.
  static const List<String> categories = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
  ];

  static ChartElement chart({
    required String id,
    required ChartType type,
    required SlideSize stage,
  }) {
    // Circular charts read best at close to square; cartesian ones want width.
    final size = switch (type) {
      ChartType.pie || ChartType.doughnut =>
        (stage.height * 0.55).clamp(240.0, 420.0),
      _ => (stage.width * 0.42).clamp(360.0, 620.0),
    };
    final height = type.isCircular ? size : size * 0.62;
    return ChartElement(
      id: id,
      chartType: type,
      categories: categories,
      series: [
        ChartSeries(name: 'Series 1', values: const [24, 38, 31, 45]),
        ChartSeries(name: 'Series 2', values: const [12, 19, 26, 22]),
      ],
      showLegend: true,
      legendPos: 'b',
      boundingBox: _centeredBox(stage, size, height),
    );
  }

  static TableElement table({
    required String id,
    required SlideSize stage,
    int rows = 4,
    int columns = 3,
  }) {
    final width = (stage.width * 0.5).clamp(360.0, 760.0);
    final rowHeight = 44.0;
    final cells = <List<TableCell>>[
      for (var r = 0; r < rows; r++)
        [
          for (var c = 0; c < columns; c++)
            TableCell.text(
              r == 0 ? 'Header ${c + 1}' : 'Cell $r.${c + 1}',
            ),
        ],
    ];
    return TableElement(
      id: id,
      grid: TableGrid(
        columns: List.generate(columns, (_) => GridCol()),
        rows: List.generate(rows, (_) => const GridRow(height: 44000)),
      ),
      rows: cells,
      firstRow: true,
      bandRow: true,
      boundingBox: _centeredBox(stage, width, rowHeight * rows),
    );
  }

  /// Text box used when a chart needs a heading inserted alongside it.
  static TextElement heading({
    required String id,
    required SlideSize stage,
    required String text,
  }) =>
      TextElement(
        id: id,
        runs: [TextRun(text: text, style: const RunStyle(fontSize: 28, fontWeight: 600))],
        boundingBox: _centeredBox(stage, math.min(stage.width * 0.5, 640), 56),
      );

  /// A centred box of [width] x [height] on the stage.
  static List<double> _centeredBox(SlideSize stage, double width, double height) => [
        (stage.width - width) / 2,
        (stage.height - height) / 2,
        width,
        height,
      ];

  /// Where an inserted element should land, given the visible viewport in stage
  /// coordinates. Keeps the new element on screen instead of under the panels.
  static List<double> atViewportCentre(
    SlideSize stage,
    Rect viewport,
    double width,
    double height,
  ) {
    final centreX = viewport.center.dx;
    final centreY = viewport.center.dy;
    return [
      (centreX - width / 2).clamp(0.0, math.max(0.0, stage.width - width)),
      (centreY - height / 2).clamp(0.0, math.max(0.0, stage.height - height)),
      width,
      height,
    ];
  }
}