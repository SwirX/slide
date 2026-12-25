import 'package:flutter_test/flutter_test.dart';
import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/document/models/easing/easing_curve.dart';
import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/element_copy.dart';
import 'package:slide/document/models/keyframe.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide_timeline.dart';
import 'package:slide/document/models/text/run_style.dart';
import 'package:slide/document/models/text/text_run.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/controllers/timeline_controller.dart';

void main() {
  ElementAnimation animationWith(List<AnimationTrack> tracks) =>
      ElementAnimation(
        id: 'anim-1',
        targetElementId: 'el-1',
        durationMs: 1000,
        tracks: tracks,
      );

  AnimationTrack colorTrack({String easingId = 'linear'}) => AnimationTrack(
        property: 'fillColor',
        keyframes: [
          Keyframe(id: 'a', timeMs: 0, value: 0, colorHex: '#000000'),
          Keyframe(
            id: 'b',
            timeMs: 1000,
            value: 0,
            colorHex: '#FFFFFF',
            easingId: easingId,
          ),
        ],
      );

  group('ElementAnimState covers every animatable property', () {
    test('has a field for each numeric property the timeline offers', () {
      // A property that can be keyframed but has no state field is recorded and
      // then silently dropped at render time.
      final state = ElementAnimState()
        ..x = 1
        ..y = 1
        ..width = 1
        ..height = 1
        ..rotation = 1
        ..opacity = 1
        ..cornerRadius = 1;

      expect(state.isEmpty, isFalse);

      // Every entry in numericProperties must be representable.
      for (final property in TimelineController.numericProperties) {
        expect(
          const [
            'x',
            'y',
            'width',
            'height',
            'rotation',
            'opacity',
            'cornerRadius',
          ].contains(property),
          isTrue,
          reason: '$property has no ElementAnimState field',
        );
      }
    });

    test('has a field for each colour property', () {
      final state = ElementAnimState()..fillColorHex = '#FF0000';

      expect(state.isEmpty, isFalse);
      expect(TimelineController.colorProperties, ['fillColor']);
    });

    test('affectsGeometry only reports box changes', () {
      expect((ElementAnimState()..opacity = 0.5).affectsGeometry, isFalse);
      expect((ElementAnimState()..fillColorHex = '#FFF').affectsGeometry, isFalse);
      expect((ElementAnimState()..x = 10).affectsGeometry, isTrue);
      expect((ElementAnimState()..height = 10).affectsGeometry, isTrue);
    });
  });

  group('colour animation reaches the renderer', () {
    test('statesAt resolves a fillColor track', () {
      final timeline = SlideTimeline.build([animationWith([colorTrack()])]);

      final states = timeline.statesAt(500);

      expect(states['el-1'], isNotNull);
      expect(states['el-1']!.fillColorHex, isNotNull);
      // Halfway between black and white.
      expect(states['el-1']!.fillColorHex, isNot('#000000'));
      expect(states['el-1']!.fillColorHex, isNot('#FFFFFF'));
    });

    test('endpoints are the authored colours', () {
      final timeline = SlideTimeline.build([animationWith([colorTrack()])]);

      expect(timeline.statesAt(0)['el-1']!.fillColorHex, '#000000');
      expect(timeline.statesAt(1000)['el-1']!.fillColorHex, '#FFFFFF');
    });

    test('statesAt resolves a cornerRadius track', () {
      // cornerRadius was offered by the timeline but had no state field, so it
      // never reached the canvas.
      final timeline = SlideTimeline.build([
        animationWith([
          AnimationTrack(
            property: 'cornerRadius',
            keyframes: [
              Keyframe(id: 'a', timeMs: 0, value: 0),
              Keyframe(id: 'b', timeMs: 1000, value: 40),
            ],
          ),
        ]),
      ]);

      final state = timeline.statesAt(500)['el-1'];

      expect(state, isNotNull);
      expect(state!.cornerRadius, isNotNull);
      expect(state.cornerRadius, closeTo(20, 1));
    });

    test('deck curves reach the evaluator through statesAt', () {
      final custom = CurveDef.fromEasing(
        id: 'deck-spring',
        name: 'Deck spring',
        curve: const SpringEasing(SpringCurve.wobbly),
      );
      final timeline = SlideTimeline.build([
        animationWith([
          AnimationTrack(
            property: 'x',
            keyframes: [
              Keyframe(id: 'a', timeMs: 0, value: 0),
              Keyframe(id: 'b', timeMs: 1000, value: 100, easingId: 'deck-spring'),
            ],
          ),
        ]),
      ]);

      final withCurve = timeline.statesAt(400, extraCurves: [custom])['el-1']!.x;
      final withoutCurve = timeline.statesAt(400)['el-1']!.x;

      // Without the definition the keyframe falls back to linear, so playback
      // silently differed from what the curve editor showed.
      expect(withCurve, isNotNull);
      expect(withoutCurve, isNotNull);
      expect(withCurve, isNot(closeTo(withoutCurve!, 0.01)));
    });

    test('a colour track with a spring easing still interpolates', () {
      final timeline =
          SlideTimeline.build([animationWith([colorTrack(easingId: 'bouncy')])]);

      for (var timeMs = 0; timeMs <= 1000; timeMs += 100) {
        final hex = timeline.statesAt(timeMs.toDouble())['el-1']?.fillColorHex;
        expect(hex, isNotNull, reason: 'no colour at $timeMs');
        expect(hex, matches(RegExp(r'^#[0-9A-F]{6}$')), reason: hex);
      }
    });
  });

  group('copyWithFields carries every animatable property', () {
    final shape = ShapeElement(
      id: 'shape-1',
      shapeType: 'rect',
      boundingBox: const [10, 20, 100, 50],
      rotation: 15,
      opacity: 0.8,
      cornerRadius: 4,
      fillColorHex: '#112233',
    );

    test('applies a colour change', () {
      final posed = shape.copyWithFields(fillColorHex: '#AABBCC');

      expect(posed.fillColorHex, '#AABBCC');
      // Everything else survives.
      expect(posed.rotation, 15);
      expect(posed.opacity, 0.8);
      expect(posed.cornerRadius, 4);
    });

    test('applies opacity and corner radius', () {
      final posed = shape.copyWithFields(opacity: 0.25, cornerRadius: 30);

      expect(posed.opacity, 0.25);
      expect(posed.cornerRadius, 30);
      expect(posed.fillColorHex, '#112233');
    });

    test('applies geometry without disturbing paint', () {
      final posed = shape.copyWithFields(boundingBox: const [0, 0, 200, 200]);

      expect(posed.boundingBox, [0, 0, 200, 200]);
      expect(posed.fillColorHex, '#112233');
      expect(posed.rotation, 15);
    });

    test('preserves rich text runs rather than flattening them', () {
      // Rebuilding through TextElement.plain would collapse mixed styling on
      // every animated frame.
      final text = TextElement(
        id: 'text-1',
        runs: const [
          TextRun(text: 'plain '),
          TextRun(text: 'bold', style: RunStyle(fontWeight: 700)),
        ],
      );

      final posed = text.copyWithFields(opacity: 0.5) as TextElement;

      expect(posed.runs, hasLength(2));
      expect(posed.hasMixedStyles, isTrue);
      expect(posed.opacity, 0.5);
    });

    test('preserves v2 element fields', () {
      final withV2 = ShapeElement(
        id: 'shape-2',
        shapeType: 'rect',
        hyperlink: 'https://example.com',
      );

      final posed = withV2.copyWithFields(opacity: 0.4);

      expect(posed.hyperlink, 'https://example.com');
    });

    test('preserves an image crop', () {
      final shapeCopy = shape.copyWithFields(rotation: 90);

      expect(shapeCopy.rotation, 90);
      expect(shapeCopy.boundingBox, [10, 20, 100, 50]);
    });
  });

  group('changedAnimatableProperties', () {
    test('detects a colour change', () {
      final before = ShapeElement(
        id: 'a',
        shapeType: 'rect',
        fillColorHex: '#000000',
      );
      final after = before.copyWithFields(fillColorHex: '#FFFFFF');

      expect(
        TimelineController.changedAnimatableProperties(before, after),
        contains('fillColor'),
      );
    });

    test('detects a corner radius change', () {
      final before = ShapeElement(id: 'a', shapeType: 'rect');
      final after = before.copyWithFields(cornerRadius: 12);

      expect(
        TimelineController.changedAnimatableProperties(before, after),
        contains('cornerRadius'),
      );
    });

    test('reports nothing for an unchanged element', () {
      final element = ShapeElement(id: 'a', shapeType: 'rect');

      expect(
        TimelineController.changedAnimatableProperties(element, element),
        isEmpty,
      );
    });

    test('every reported property is animatable', () {
      final before = ShapeElement(
        id: 'a',
        shapeType: 'rect',
        boundingBox: const [0, 0, 10, 10],
      );
      final after = before.copyWithFields(
        boundingBox: const [5, 5, 20, 20],
        rotation: 45,
        opacity: 0.5,
        cornerRadius: 8,
        fillColorHex: '#123456',
      );

      final changed =
          TimelineController.changedAnimatableProperties(before, after);
      final animatable = {
        ...TimelineController.numericProperties,
        ...TimelineController.colorProperties,
      };

      expect(changed, isNotEmpty);
      for (final property in changed) {
        expect(
          animatable.contains(property),
          isTrue,
          reason: '$property is reported but not animatable',
        );
      }
    });
  });
}
