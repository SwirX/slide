import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/deck/slide_size.dart';
import 'package:slide/ui/components/element_content_view.dart';
import 'package:slide/ui/components/insert_defaults.dart';
import 'package:slide/ui/controllers/canvas_tool.dart';

void main() {
  group('CanvasTool', () {
    test('chart and table insert on select instead of waiting for a drag', () {
      // Their useful size comes from their data, so a drag-created box would be
      // mis-sized until the user resized it anyway.
      expect(CanvasTool.chart.insertsOnSelect, isTrue);
      expect(CanvasTool.table.insertsOnSelect, isTrue);
      expect(CanvasTool.chart.isCreationTool, isFalse);
      expect(CanvasTool.table.isCreationTool, isFalse);
    });

    test('every other tool still waits for a drag', () {
      for (final tool in CanvasTool.values) {
        if (tool == CanvasTool.select) continue;
        final insertsImmediately = tool.insertsOnSelect;
        expect(tool.isCreationTool, isNot(insertsImmediately),
            reason: '${tool.name} is inconsistent');
      }
    });
  });

  group('InsertDefaults', () {
    const stage = SlideSize();

    test('a chart arrives with data, not an empty frame', () {
      final chart = InsertDefaults.chart(
        id: 'c1',
        type: ChartType.column,
        stage: stage,
      );

      expect(chart.id, 'c1');
      expect(chart.chartType, ChartType.column);
      expect(chart.categories, isNotEmpty);
      expect(chart.series, isNotEmpty);
      for (final series in chart.series) {
        expect(series.values, isNotEmpty);
        // A category per point, or the chart painter cannot plot it.
        expect(series.values, hasLength(chart.categories.length));
      }
    });

    test('a chart lands on the stage and is a sensible size', () {
      final chart = InsertDefaults.chart(
        id: 'c1',
        type: ChartType.column,
        stage: stage,
      );
      final [x, y, width, height] = chart.boundingBox;

      expect(width, greaterThan(200));
      expect(height, greaterThan(150));
      // Fully inside the stage.
      expect(x, greaterThanOrEqualTo(0));
      expect(y, greaterThanOrEqualTo(0));
      expect(x + width, lessThanOrEqualTo(stage.width));
      expect(y + height, lessThanOrEqualTo(stage.height));
    });

    test('a circular chart is close to square', () {
      for (final type in [ChartType.pie, ChartType.doughnut]) {
        final chart = InsertDefaults.chart(id: 'c', type: type, stage: stage);
        final aspect =
            chart.boundingBox[2] / chart.boundingBox[3];
        expect(aspect, closeTo(1.0, 0.15), reason: '$type should be square-ish');
      }
    });

    test('a cartesian chart is wider than tall', () {
      final chart = InsertDefaults.chart(
        id: 'c',
        type: ChartType.column,
        stage: stage,
      );
      expect(chart.boundingBox[2], greaterThan(chart.boundingBox[3]));
    });

    test('a table arrives rectangular with a header row', () {
      final table = InsertDefaults.table(id: 't1', stage: stage);

      expect(table.rows, hasLength(4));
      for (final row in table.rows) {
        expect(row, hasLength(3));
      }
      expect(table.firstRow, isTrue, reason: 'the first row reads as a header');
      // The grid must agree with the cells, or export writes a mismatched table.
      expect(table.grid.columns, hasLength(3));
      expect(table.grid.rows, hasLength(4));
    });

    test('a table fits the stage', () {
      final table = InsertDefaults.table(id: 't1', stage: stage);
      final [x, y, width, height] = table.boundingBox;
      expect(x + width, lessThanOrEqualTo(stage.width));
      expect(y + height, lessThanOrEqualTo(stage.height));
    });

    test('a viewport-centre box stays inside the stage', () {
      final stage = const SlideSize(width: 1600, height: 900);
      // A viewport that hugs the top-left corner, as the canvas does when the
      // panels are open and the user is scrolled away from centre.
      final box = InsertDefaults.atViewportCentre(
        stage,
        const Rect.fromLTWH(0, 0, 400, 300),
        600,
        400,
      );
      expect(box[0], greaterThanOrEqualTo(0));
      expect(box[1], greaterThanOrEqualTo(0));
      expect(box[0] + box[2], lessThanOrEqualTo(stage.width));
      expect(box[1] + box[3], lessThanOrEqualTo(stage.height));
    });
  });

  group('ElementContentView', () {
    Future<void> pumpElement(WidgetTester tester, Object element) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 640,
              height: 400,
              child: ElementContentView(element: element as dynamic),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('renders a chart without throwing', (tester) async {
      await pumpElement(
        tester,
        InsertDefaults.chart(
          id: 'c1',
          type: ChartType.column,
          stage: const SlideSize(),
        ),
      );
      expect(find.byType(CustomPaint), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders a table without throwing', (tester) async {
      await pumpElement(
        tester,
        InsertDefaults.table(id: 't1', stage: const SlideSize()),
      );
      expect(tester.takeException(), isNull);
      // The header text is visible, so the table is really drawn rather than an
      // empty frame.
      expect(find.textContaining('Header 1'), findsOneWidget);
    });

    testWidgets('renders every chart type', (tester) async {
      for (final type in ChartType.values) {
        await pumpElement(
          tester,
          InsertDefaults.chart(id: 'c', type: type, stage: const SlideSize()),
        );
        expect(tester.takeException(), isNull, reason: '$type failed to render');
      }
    });
  });
}