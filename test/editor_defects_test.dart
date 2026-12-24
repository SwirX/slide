import 'package:flutter_test/flutter_test.dart';
import 'package:slide/ui/controllers/chrome_visibility.dart';
import 'package:slide/ui/controllers/element_placement.dart';
import 'package:slide/document/models/shape_element.dart';

void main() {
  group('ChromeVisibility', () {
    test('starts visible', () {
      expect(ChromeVisibility().value, isTrue);
    });

    test('suppressDuring hides then restores', () async {
      final visibility = ChromeVisibility();
      final observed = <bool>[];
      visibility.addListener(() => observed.add(visibility.value));

      await visibility.suppressDuring(() async {
        expect(visibility.value, isFalse);
      });

      expect(visibility.value, isTrue);
      expect(observed, [false, true]);
    });

    test('restores even when the action throws', () async {
      // A failing capture must not leave the editor permanently without
      // selection handles.
      final visibility = ChromeVisibility();

      await expectLater(
        visibility.suppressDuring(() async => throw StateError('capture failed')),
        throwsStateError,
      );

      expect(visibility.value, isTrue);
    });

    test('returns the action result', () async {
      final visibility = ChromeVisibility();

      final result = await visibility.suppressDuring(() async => 42);

      expect(result, 42);
    });

    test('nested suppression restores to the outer value', () async {
      final visibility = ChromeVisibility();

      await visibility.suppressDuring(() async {
        await visibility.suppressDuring(() async {
          expect(visibility.value, isFalse);
        });
        // The inner call restored to false, not to true, so the outer
        // suppression is still in force.
        expect(visibility.value, isFalse);
      });

      expect(visibility.value, isTrue);
    });
  });

  group('ElementPlacement', () {
    const stageWidth = 1600.0;
    const stageHeight = 900.0;

    test('centres an element when no anchor is given', () {
      final box = ElementPlacement.boxFor(
        stageWidth: stageWidth,
        stageHeight: stageHeight,
      );

      final centreX = box[0] + box[2] / 2;
      final centreY = box[1] + box[3] / 2;
      expect(centreX, closeTo(stageWidth / 2, 0.5));
      expect(centreY, closeTo(stageHeight / 2, 0.5));
    });

    test('centres the element on the anchor point', () {
      final box = ElementPlacement.boxFor(
        stageWidth: stageWidth,
        stageHeight: stageHeight,
        anchor: (x: 400, y: 300),
      );

      expect(box[0] + box[2] / 2, closeTo(400, 0.5));
      expect(box[1] + box[3] / 2, closeTo(300, 0.5));
    });

    test('sizes to a fraction of the stage, not a fixed default', () {
      // The old behaviour handed every element [50, 50, 200, 50], so an image
      // arrived at text-box proportions in the corner.
      final box = ElementPlacement.boxFor(
        stageWidth: stageWidth,
        stageHeight: stageHeight,
      );

      expect(box[2], closeTo(stageWidth * 0.34, 0.5));
      expect(box[3], closeTo(stageHeight * 0.34, 0.5));
    });

    test('preserves a portrait aspect ratio', () {
      final box = ElementPlacement.boxFor(
        stageWidth: stageWidth,
        stageHeight: stageHeight,
        naturalSize: (width: 600, height: 1200),
      );

      expect(box[2] / box[3], closeTo(0.5, 0.01));
      // Fitted inside the budget, so the long edge is the constraint.
      expect(box[3], lessThanOrEqualTo(stageHeight * 0.34 + 0.5));
    });

    test('preserves a landscape aspect ratio', () {
      final box = ElementPlacement.boxFor(
        stageWidth: stageWidth,
        stageHeight: stageHeight,
        naturalSize: (width: 1920, height: 1080),
      );

      expect(box[2] / box[3], closeTo(16 / 9, 0.01));
    });

    test('a degenerate natural size falls back to the stage fraction', () {
      final box = ElementPlacement.boxFor(
        stageWidth: stageWidth,
        stageHeight: stageHeight,
        naturalSize: (width: 0, height: 0),
      );

      expect(box[2], closeTo(stageWidth * 0.34, 0.5));
    });

    test('clamps an element anchored past the right edge', () {
      final box = ElementPlacement.boxFor(
        stageWidth: stageWidth,
        stageHeight: stageHeight,
        anchor: (x: stageWidth + 500, y: stageHeight / 2),
      );

      expect(box[0] + box[2], lessThanOrEqualTo(stageWidth));
      expect(box[0], greaterThanOrEqualTo(ElementPlacement.edgeMargin - 0.01));
    });

    test('clamps an element anchored past the top-left corner', () {
      final box = ElementPlacement.boxFor(
        stageWidth: stageWidth,
        stageHeight: stageHeight,
        anchor: (x: -900, y: -900),
      );

      expect(box[0], greaterThanOrEqualTo(ElementPlacement.edgeMargin - 0.01));
      expect(box[1], greaterThanOrEqualTo(ElementPlacement.edgeMargin - 0.01));
    });

    test('an element wider than the stage is pinned to the origin', () {
      final box = ElementPlacement.boxFor(
        stageWidth: 200,
        stageHeight: 200,
        stageFraction: 4.0,
      );

      expect(box[0], 0);
      expect(box[1], 0);
    });

    test('cascade offsets repeat insertions', () {
      final first = ElementPlacement.boxFor(
        stageWidth: stageWidth,
        stageHeight: stageHeight,
      );
      final second = ElementPlacement.boxFor(
        stageWidth: stageWidth,
        stageHeight: stageHeight,
        cascadeIndex: 1,
      );

      expect(second[0] - first[0], closeTo(ElementPlacement.cascadeStep, 0.01));
      expect(second[1] - first[1], closeTo(ElementPlacement.cascadeStep, 0.01));
    });

    test('cascadeIndexFor returns zero on an empty slide', () {
      expect(
        ElementPlacement.cascadeIndexFor(const [], left: 100, top: 100),
        0,
      );
    });

    test('cascadeIndexFor steps past an occupied origin', () {
      final occupied = ShapeElement(
        id: 'a',
        shapeType: 'rect',
        boundingBox: const [100, 100, 50, 50],
      );

      expect(
        ElementPlacement.cascadeIndexFor(
          [occupied],
          left: 100,
          top: 100,
        ),
        1,
      );
    });

    test('cascadeIndexFor steps past a run of cascaded elements', () {
      final existing = [
        for (var index = 0; index < 3; index++)
          ShapeElement(
            id: 'shape-$index',
            shapeType: 'rect',
            boundingBox: [
              100 + index * ElementPlacement.cascadeStep,
              100 + index * ElementPlacement.cascadeStep,
              50,
              50,
            ],
          ),
      ];

      expect(
        ElementPlacement.cascadeIndexFor(existing, left: 100, top: 100),
        3,
      );
    });

    test('cascadeIndexFor stops rather than looping forever', () {
      // A slide dense enough that every candidate is occupied must still
      // terminate.
      final existing = [
        for (var index = 0; index < 40; index++)
          ShapeElement(
            id: 'shape-$index',
            shapeType: 'rect',
            boundingBox: [
              100 + index * ElementPlacement.cascadeStep,
              100 + index * ElementPlacement.cascadeStep,
              50,
              50,
            ],
          ),
      ];

      expect(
        ElementPlacement.cascadeIndexFor(existing, left: 100, top: 100),
        lessThanOrEqualTo(12),
      );
    });

    test('text boxes are wide and short, not square', () {
      final box = ElementPlacement.textBoxFor(
        stageWidth: stageWidth,
        stageHeight: stageHeight,
      );

      expect(box[2], greaterThan(box[3] * 3));
      expect(box[3], lessThanOrEqualTo(96));
    });

    test('a text box anchored at an edge stays on stage', () {
      final box = ElementPlacement.textBoxFor(
        stageWidth: stageWidth,
        stageHeight: stageHeight,
        anchor: (x: 0, y: stageHeight),
      );

      expect(box[0], greaterThanOrEqualTo(ElementPlacement.edgeMargin - 0.01));
      expect(box[1] + box[3], lessThanOrEqualTo(stageHeight));
    });
  });
}
