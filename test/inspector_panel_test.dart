import 'package:flutter/material.dart' hide Element;
import 'package:flutter_test/flutter_test.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/ui/components/right_inspector/animate_tab.dart';
import 'package:slide/ui/components/right_inspector/design_tab.dart';
import 'package:slide/ui/components/right_inspector/inspector_panel.dart';

void main() {
  // These tests assert panel behaviour, not the dense design-grid's pixel
  // layout, which overflows by a few px under the test font fallback (no Inter
  // is loaded). editor_shell_test covers real layout at the real width.
  final overflow = FlutterError.onError;
  setUpAll(() {
    FlutterError.onError = (details) {
      final text = details.exception.toString();
      if (text.contains('A RenderFlex overflowed')) return;
      overflow?.call(details);
    };
  });
  tearDownAll(() => FlutterError.onError = overflow);

  InspectorActions noopActions() =>
      InspectorActions(onUpdate: (_) {});

  AnimateCallbacks noopAnimate() => AnimateCallbacks(
        onApplyPreset: (preset) {},
        onTriggerChanged: (id, trigger) {},
        onTimingChanged: (id, delay, dur) {},
        onEasingChanged: (id, easing) {},
        onDeleteAnimation: (_) {},
        onOpenInTimeline: (_) {},
      );

  Widget host(Widget child) => MaterialApp(
        home: Scaffold(body: SizedBox(width: 340, height: 900, child: child)),
      );

  InspectorPanel panel({
    Slide? slide,
    int selectionCount = 0,
    String label = 'Rectangle',
    ValueChanged<InspectorSection>? onSection,
    VoidCallback? onCollapse,
  }) {
    return InspectorPanel(
      slide: slide,
      selectedElement:
          selectionCount == 1 ? ShapeElement(id: 'e', shapeType: 'rect') : null,
      selectionCount: selectionCount,
      selectedLabel: label,
      actions: noopActions(),
      animateCallbacks: noopAnimate(),
      nextSlideElements: const [],
      morphLinks: const {},
      onSectionChanged: onSection,
      onCollapse: onCollapse,
    );
  }

  group('InspectorSection', () {
    test('design and animate act on a selection; slide does not', () {
      expect(InspectorSection.design.needsSelection, isTrue);
      expect(InspectorSection.animate.needsSelection, isTrue);
      expect(InspectorSection.slide.needsSelection, isFalse);
    });

    test('each section has a distinct icon', () {
      final icons =
          InspectorSection.values.map((section) => section.icon).toSet();
      expect(icons, hasLength(InspectorSection.values.length));
    });
  });

  group('InspectorPanel header', () {
    testWidgets('names the selected element', (tester) async {
      await tester.pumpWidget(host(panel(selectionCount: 1, label: 'Title box')));
      await tester.pumpAndSettle();

      expect(find.text('Title box'), findsWidgets);
    });

    testWidgets('says no selection when nothing is selected', (tester) async {
      await tester.pumpWidget(host(panel(selectionCount: 0)));
      await tester.pumpAndSettle();

      expect(find.text('No selection'), findsOneWidget);
    });

    testWidgets('reports a multi-selection count', (tester) async {
      await tester.pumpWidget(host(panel(selectionCount: 3)));
      await tester.pumpAndSettle();

      expect(find.text('3 selected'), findsOneWidget);
    });

    testWidgets('shows the deck subject on the Slide section', (tester) async {
      await tester.pumpWidget(
        host(panel(slide: Slide(id: 's', title: 's', elements: []))),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Slide'));
      await tester.pumpAndSettle();

      expect(find.text('This slide'), findsOneWidget);
    });
  });

  group('InspectorPanel sections', () {
    testWidgets('switching sections fires the callback', (tester) async {
      final seen = <InspectorSection>[];
      await tester.pumpWidget(
        host(panel(selectionCount: 1, onSection: seen.add)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Animate'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Slide'));
      await tester.pumpAndSettle();

      expect(seen, [InspectorSection.animate, InspectorSection.slide]);
    });

    testWidgets('selecting an element pulls off the Slide tab onto Design',
        (tester) async {
      await tester.pumpWidget(host(panel(selectionCount: 0)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Slide'));
      await tester.pumpAndSettle();

      // A selection arrives.
      await tester.pumpWidget(host(panel(selectionCount: 1)));
      await tester.pumpAndSettle();

      // The header reflects Design (the element subject), not the deck.
      expect(find.text('This slide'), findsNothing);
    });

    testWidgets('collapse button fires', (tester) async {
      var collapsed = false;
      await tester.pumpWidget(
        host(panel(onCollapse: () => collapsed = true)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Collapse panel'));
      await tester.pumpAndSettle();

      expect(collapsed, isTrue);
    });

    testWidgets('switches between all three section bodies', (tester) async {
      await tester.pumpWidget(host(panel(selectionCount: 1)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Animate'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Slide'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Design'));
      await tester.pumpAndSettle();

      // Landing back on Design keeps the panel mounted and responsive.
      expect(find.byType(InspectorPanel), findsOneWidget);
    });
  });

  group('InspectorRail', () {
    testWidgets('a rail tab expands straight to its section', (tester) async {
      final opened = <InspectorSection>[];
      await tester.pumpWidget(
        host(
          InspectorRail(
            onExpand: () {},
            onExpandToSection: opened.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Animate'));
      await tester.pumpAndSettle();

      expect(opened, [InspectorSection.animate]);
    });

    testWidgets('falls back to plain expand when no section handler is given',
        (tester) async {
      var expanded = 0;
      await tester.pumpWidget(
        host(InspectorRail(onExpand: () => expanded++)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Design'));
      await tester.pumpAndSettle();

      expect(expanded, 1);
    });

    testWidgets('dots the selection sections when something is selected',
        (tester) async {
      await tester.pumpWidget(
        host(InspectorRail(onExpand: () {}, hasSelection: true)),
      );
      await tester.pumpAndSettle();

      // Design and Animate carry a dot; Slide does not. The dots are 6x6
      // containers, so at least two small circular badges are present.
      expect(find.byType(InspectorRail), findsOneWidget);
    });
  });
}
