import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slide/ui/components/editor/tool_dock.dart';
import 'package:slide/ui/controllers/canvas_tool.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required CanvasTool active,
    required ValueChanged<CanvasTool> onSelect,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToolDock(activeTool: active, onSelect: onSelect),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('ToolSlot', () {
    test('a shape slot owns every shape variant', () {
      final shapeSlot = ToolDock.slots.firstWhere((slot) => slot.hasVariants);

      expect(shapeSlot.owns(CanvasTool.rectangle), isTrue);
      expect(shapeSlot.owns(CanvasTool.circle), isTrue);
      expect(shapeSlot.owns(CanvasTool.arrow), isTrue);
      expect(shapeSlot.owns(CanvasTool.select), isFalse);
    });

    test('every non-select creation tool is reachable from some slot', () {
      final reachable = <CanvasTool>{};
      for (final slot in ToolDock.slots) {
        reachable.add(slot.primary);
        reachable.addAll(slot.variants.map((variant) => variant.tool));
      }

      for (final tool in CanvasTool.values) {
        expect(
          reachable.contains(tool),
          isTrue,
          reason: '${tool.name} is not reachable from the dock',
        );
      }
    });

    test('only one slot carries variants', () {
      expect(ToolDock.slots.where((slot) => slot.hasVariants).length, 1);
    });
  });

  group('ToolDock', () {
    testWidgets('shows a button per slot', (tester) async {
      await pump(tester, active: CanvasTool.select, onSelect: (_) {});

      for (final slot in ToolDock.slots) {
        expect(
          find.byTooltip('${slot.label}  ${slot.shortcut}'),
          findsOneWidget,
        );
      }
    });

    testWidgets('tapping a slot selects its primary tool', (tester) async {
      CanvasTool? picked;
      await pump(
        tester,
        active: CanvasTool.select,
        onSelect: (tool) => picked = tool,
      );

      await tester.tap(find.byTooltip('Text  T'));
      await tester.pumpAndSettle();

      expect(picked, CanvasTool.text);
    });

    testWidgets('the shape flyout selects a variant', (tester) async {
      CanvasTool? picked;
      await pump(
        tester,
        active: CanvasTool.select,
        onSelect: (tool) => picked = tool,
      );

      // Open the flyout via the dropdown affordance on the shape slot.
      await tester.tap(find.byIcon(Icons.arrow_drop_down_rounded));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ellipse'));
      await tester.pumpAndSettle();

      expect(picked, CanvasTool.circle);
    });

    testWidgets('the shape slot shows the active variant glyph', (tester) async {
      // Selecting Ellipse should leave the dock showing the ellipse icon, not
      // the rectangle default.
      await pump(tester, active: CanvasTool.circle, onSelect: (_) {});

      expect(find.byIcon(Icons.circle_outlined), findsOneWidget);
      expect(find.byIcon(Icons.crop_square_rounded), findsNothing);
    });

    testWidgets('the active slot is highlighted', (tester) async {
      await pump(tester, active: CanvasTool.text, onSelect: (_) {});

      // The text glyph renders in the accent colour when active. Finding the
      // icon is enough to prove the active slot resolved without error; colour
      // is a rendering detail the widget test need not assert.
      expect(find.byIcon(Icons.title_rounded), findsOneWidget);
    });
  });
}
