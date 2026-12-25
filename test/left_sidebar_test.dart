import 'package:flutter/material.dart' hide Element;
import 'package:flutter_test/flutter_test.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/components/left_sidebar.dart';
import 'package:slide/ui/components/sidebar/layer_labels.dart';
import 'package:slide/ui/components/sidebar/layer_tile.dart';
import 'package:slide/ui/components/sidebar/sidebar_data.dart';
import 'package:slide/ui/components/sidebar/slide_card.dart';

void main() {
  Slide slideWith(String id, {List<dynamic> elements = const []}) => Slide(
        id: id,
        title: id,
        elements: List.from(elements),
      );

  SidebarData dataFor({
    List<Slide>? slides,
    Slide? current,
    List<dynamic> elements = const [],
    List<String> selected = const [],
    Set<String> hidden = const {},
    Set<String> locked = const {},
    void Function(String)? onToggleVisibility,
    void Function(String)? onToggleLock,
    void Function(int)? onSelectSlide,
    void Function(String)? onSelectElement,
  }) {
    final resolvedSlides = slides ?? [slideWith('s1')];
    return SidebarData(
      slides: resolvedSlides,
      currentSlide: current ?? resolvedSlides.first,
      currentSlideIndex: 0,
      elements: List.from(elements),
      selectedIds: selected,
      hiddenElementIds: hidden,
      lockedElementIds: locked,
      onSelectSlide: (index) => onSelectSlide?.call(index),
      onAddSlide: () {},
      onDuplicateSlide: (_) {},
      onDeleteSlide: (_) {},
      onMoveSlide: (from, to) {},
      onSelectElement: (id) => onSelectElement?.call(id),
      onRenameElement: (id, name) {},
      onReorderElements: (from, to) {},
      onDuplicateElement: (_) {},
      onDeleteElement: (_) {},
      onToggleElementVisibility: onToggleVisibility,
      onToggleElementLock: onToggleLock,
    );
  }

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: SizedBox(width: 236, child: child))),
    );
    await tester.pumpAndSettle();
  }

  group('layer labels', () {
    test('a named element uses its name', () {
      final element = ShapeElement(id: 's', shapeType: 'rect', name: 'Hero box');

      expect(autoLabel(element), 'Hero box');
    });

    test('an unnamed shape is labelled by its type, capitalised', () {
      expect(autoLabel(ShapeElement(id: 's', shapeType: 'triangle')), 'Triangle');
    });

    test('empty text falls back to a generic label', () {
      expect(autoLabel(TextElement.plain(id: 't', text: '   ')), 'Text');
    });

    test('non-empty text shows its content', () {
      expect(
        autoLabel(TextElement.plain(id: 't', text: 'Agenda')),
        'Agenda',
      );
    });

    test('every element kind resolves an icon', () {
      // A missing case in the icon switch would throw; this guards the whole
      // ElementType enum has coverage.
      for (final element in [
        TextElement.plain(id: 't', text: 'x'),
        ShapeElement(id: 's', shapeType: 'star'),
      ]) {
        expect(iconFor(element), isA<IconData>());
      }
    });
  });

  group('LeftSidebar', () {
    testWidgets('shows slide and layer sections with counts', (tester) async {
      await pump(
        tester,
        LeftSidebar(
          data: dataFor(
            slides: [slideWith('s1'), slideWith('s2')],
            elements: [ShapeElement(id: 'e1', shapeType: 'rect')],
          ),
          onCollapse: () {},
        ),
      );

      expect(find.text('SLIDES'), findsOneWidget);
      expect(find.text('LAYERS'), findsOneWidget);
      expect(find.text('2'), findsWidgets); // slide count chip
      expect(find.text('1'), findsWidgets); // layer count chip
    });

    testWidgets('collapsing a section hides its list', (tester) async {
      await pump(
        tester,
        LeftSidebar(
          data: dataFor(elements: [ShapeElement(id: 'e1', shapeType: 'rect')]),
          onCollapse: () {},
        ),
      );

      expect(find.byType(LayerTile), findsOneWidget);

      await tester.tap(find.text('LAYERS'));
      await tester.pumpAndSettle();

      expect(find.byType(LayerTile), findsNothing);
    });

    testWidgets('shows an empty hint when the slide has no layers',
        (tester) async {
      await pump(tester, LeftSidebar(data: dataFor(), onCollapse: () {}));

      expect(find.text('Nothing on this slide yet'), findsOneWidget);
    });

    testWidgets('tapping a slide card selects it', (tester) async {
      var selectedIndex = -1;
      await pump(
        tester,
        LeftSidebar(
          data: dataFor(
            slides: [slideWith('s1'), slideWith('s2')],
            onSelectSlide: (index) => selectedIndex = index,
          ),
          onCollapse: () {},
        ),
      );

      await tester.tap(find.byType(SlideCard).last);
      await tester.pumpAndSettle();

      expect(selectedIndex, 1);
    });

    testWidgets('collapse button fires the callback', (tester) async {
      var collapsed = false;
      await pump(
        tester,
        LeftSidebar(data: dataFor(), onCollapse: () => collapsed = true),
      );

      await tester.tap(find.byTooltip('Collapse panel'));
      await tester.pumpAndSettle();

      expect(collapsed, isTrue);
    });
  });

  group('LayerTile', () {
    testWidgets('tap selects', (tester) async {
      var tapped = false;
      await pump(
        tester,
        LayerTile(
          element: ShapeElement(id: 'e', shapeType: 'rect'),
          selected: false,
          onTap: () => tapped = true,
          onRename: (_) {},
          onDuplicate: () {},
          onDelete: () {},
        ),
      );

      await tester.tap(find.byType(LayerTile));
      // onTap and onDoubleTap coexist, so the single tap resolves only after
      // the double-tap window closes.
      await tester.pump(const Duration(milliseconds: 400));

      expect(tapped, isTrue);
    });

    testWidgets('a hidden layer shows its status icon at rest', (tester) async {
      await pump(
        tester,
        LayerTile(
          element: ShapeElement(id: 'e', shapeType: 'rect'),
          selected: false,
          hidden: true,
          onTap: () {},
          onRename: (_) {},
          onDuplicate: () {},
          onDelete: () {},
          onToggleVisibility: () {},
        ),
      );

      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    });

    testWidgets('a locked layer shows its status icon at rest', (tester) async {
      await pump(
        tester,
        LayerTile(
          element: ShapeElement(id: 'e', shapeType: 'rect'),
          selected: false,
          locked: true,
          onTap: () {},
          onRename: (_) {},
          onDuplicate: () {},
          onDelete: () {},
          onToggleLock: () {},
        ),
      );

      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
    });

    testWidgets('double-tap opens an inline rename field', (tester) async {
      await pump(
        tester,
        LayerTile(
          element: ShapeElement(id: 'e', shapeType: 'rect', name: 'Box'),
          selected: false,
          onTap: () {},
          onRename: (_) {},
          onDuplicate: () {},
          onDelete: () {},
        ),
      );

      await tester.tap(find.byType(LayerTile));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.byType(LayerTile));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);
    });
  });

  group('LeftSidebarRail', () {
    testWidgets('shows slide and layer counts', (tester) async {
      await pump(
        tester,
        LeftSidebarRail(
          onExpand: () {},
          slideCount: 7,
          layerCount: 3,
        ),
      );

      expect(find.text('7'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('any rail button expands the panel', (tester) async {
      var expanded = 0;
      await pump(
        tester,
        LeftSidebarRail(
          onExpand: () => expanded++,
          slideCount: 2,
          layerCount: 1,
        ),
      );

      await tester.tap(find.byTooltip('2 slides'));
      await tester.tap(find.byTooltip('1 layers on this slide'));
      await tester.pumpAndSettle();

      expect(expanded, 2);
    });
  });
}
