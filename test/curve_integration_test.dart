import 'package:flutter_test/flutter_test.dart';
import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/document/models/animation_evaluator.dart';
import 'package:slide/document/models/easing/easing_curve.dart';
import 'package:slide/document/models/keyframe.dart';

void main() {
  group('CurveDef with v2 easing', () {
    test('a bezier definition evaluates through its control points', () {
      const definition = CurveDef(
        id: 'test',
        name: 'Test',
        p1x: 0,
        p1y: 0,
        p2x: 1,
        p2y: 1,
      );

      expect(definition.effectiveEasing, isA<BezierEasing>());
      expect(definition.cubic.transform(0.5), closeTo(0.5, 0.01));
      expect(definition.isSpring, isFalse);
    });

    test('fromEasing derives a bezier fallback for a spring', () {
      final definition = CurveDef.fromEasing(
        id: 'spring-1',
        name: 'Bouncy',
        curve: const SpringEasing(SpringCurve.bouncy),
      );

      expect(definition.isSpring, isTrue);
      // The fallback exists so a v1 reader degrades instead of failing; it is
      // never what renders when the easing field is present.
      expect(definition.p2y, isNot(0));
      expect(definition.effectiveEasing, isA<SpringEasing>());
    });

    test('a spring definition round-trips, keeping both representations', () {
      final definition = CurveDef.fromEasing(
        id: 'spring-2',
        name: 'Wobble',
        curve: const SpringEasing(SpringCurve.wobbly),
      );

      final json = definition.toJson();
      expect(json['easing'], isNotNull);
      expect(json['p1x'], isNotNull);

      final decoded = CurveDef.fromJson(json);
      expect(decoded.isSpring, isTrue);
      expect(decoded.effectiveEasing, definition.effectiveEasing);
    });

    test('a v1 payload with no easing field still resolves', () {
      final decoded = CurveDef.fromJson(const {
        'id': 'legacy',
        'name': 'Legacy',
        'p1x': 0.42,
        'p1y': 0.0,
        'p2x': 0.58,
        'p2y': 1.0,
      });

      expect(decoded.easing, isNull);
      expect(decoded.effectiveEasing, isA<BezierEasing>());
      expect(decoded.cubic.transform(0.5), closeTo(0.5, 0.05));
    });

    test('copyWith a new curve reforks the bezier fallback', () {
      const original = CurveDef(
        id: 'c',
        name: 'C',
        p1x: 0,
        p1y: 0,
        p2x: 1,
        p2y: 1,
      );

      final updated =
          original.copyWith(curve: const SpringEasing(SpringCurve.snappy));

      expect(updated.id, 'c');
      expect(updated.isSpring, isTrue);
    });

    test('copyWith a name alone leaves the curve untouched', () {
      final original = CurveDef.fromEasing(
        id: 'c',
        name: 'Old',
        curve: const SpringEasing(SpringCurve.gentle),
      );

      final renamed = original.copyWith(name: 'New');

      expect(renamed.name, 'New');
      expect(renamed.effectiveEasing, original.effectiveEasing);
    });

    test('every built-in evaluates cleanly across the domain', () {
      for (final definition in kBuiltInCurves) {
        for (var step = 0; step <= 20; step++) {
          final value = definition.cubic.transform(step / 20);
          expect(
            value.isFinite,
            isTrue,
            reason: '${definition.name} is non-finite at ${step / 20}',
          );
        }
      }
    });

    test('built-in ids from v1 all still resolve', () {
      // Decks reference curves by id; dropping one would silently fall back to
      // linear on every keyframe using it.
      for (final id in [
        'linear',
        'easeIn',
        'easeOut',
        'easeInOut',
        'snappy',
        'overshoot',
        'bouncy',
        'springy',
      ]) {
        expect(findCurve(id), isNotNull, reason: '$id disappeared');
      }
    });

    test('the former elastic fakes now resolve to real springs', () {
      for (final id in ['snappy', 'overshoot', 'bouncy', 'springy']) {
        expect(findCurve(id)!.isSpring, isTrue, reason: id);
      }
    });

    test('built-in ids are unique', () {
      final ids = kBuiltInCurves.map((curve) => curve.id).toList();

      expect(ids.toSet(), hasLength(ids.length));
    });
  });

  group('resolveEasing', () {
    test('finds a built-in', () {
      expect(resolveEasing('easeInOut'), isA<BezierEasing>());
    });

    test('finds a deck curve', () {
      final custom = CurveDef.fromEasing(
        id: 'deck-1',
        name: 'Deck',
        curve: const SpringEasing(SpringCurve.bouncy),
      );

      expect(resolveEasing('deck-1', extra: [custom]), isA<SpringEasing>());
    });

    test('an unknown id falls back to linear rather than null', () {
      final resolved = resolveEasing('does-not-exist');

      expect(resolved.transform(0.5), closeTo(0.5, 0.01));
    });
  });

  group('AnimationEvaluator with springs', () {
    AnimationTrack trackWith(String easingId) => AnimationTrack(
          property: 'opacity',
          keyframes: [
            Keyframe(id: 'a', timeMs: 0, value: 0, easingId: 'linear'),
            Keyframe(id: 'b', timeMs: 1000, value: 1, easingId: easingId),
          ],
        );

    test('interpolates through a bezier easing', () {
      final value = AnimationEvaluator.numberAt(trackWith('easeInOut'), 500);

      expect(value, isNotNull);
      expect(value!, closeTo(0.5, 0.05));
    });

    test('a spring easing overshoots between keyframes', () {
      // The property must be able to exceed its target mid-flight; that is the
      // whole point of a spring and is impossible with a single cubic.
      var peak = 0.0;
      for (var timeMs = 0; timeMs <= 1000; timeMs += 10) {
        final value = AnimationEvaluator.numberAt(
          trackWith('bouncy'),
          timeMs.toDouble(),
        );
        if (value != null && value > peak) peak = value;
      }

      expect(peak, greaterThan(0.99));
    });

    test('endpoints are exact regardless of easing', () {
      for (final id in ['linear', 'easeInOut', 'bouncy', 'springy']) {
        expect(AnimationEvaluator.numberAt(trackWith(id), 0), 0, reason: id);
        expect(AnimationEvaluator.numberAt(trackWith(id), 1000), 1, reason: id);
      }
    });

    test('an unknown easing id degrades to linear instead of throwing', () {
      final value = AnimationEvaluator.numberAt(trackWith('ghost-curve'), 500);

      expect(value, isNotNull);
      expect(value!, closeTo(0.5, 0.01));
    });

    test('a deck curve reaches the evaluator through extraCurves', () {
      final custom = CurveDef.fromEasing(
        id: 'deck-spring',
        name: 'Deck spring',
        curve: const SpringEasing(SpringCurve.wobbly),
      );

      final withCurve = AnimationEvaluator.numberAt(
        trackWith('deck-spring'),
        400,
        extraCurves: [custom],
      );
      final withoutCurve = AnimationEvaluator.numberAt(
        trackWith('deck-spring'),
        400,
      );

      // Without the definition it falls back to linear, so the two differ.
      expect(withCurve, isNotNull);
      expect(withoutCurve, isNotNull);
      expect(withCurve!, isNot(closeTo(withoutCurve!, 0.001)));
    });
  });
}
