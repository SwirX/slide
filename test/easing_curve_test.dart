import 'package:flutter_test/flutter_test.dart';
import 'package:slide/document/models/easing/easing_curve.dart';

void main() {
  group('BezierCurve', () {
    test('anchors are exact at both ends', () {
      // Every easing must start at 0 and end at 1 or animation endpoints drift.
      for (final preset in [
        BezierCurve.linear,
        BezierCurve.ease,
        BezierCurve.easeInOut,
        BezierCurve.backOut,
        BezierCurve.expoIn,
      ]) {
        expect(preset.transform(0), 0);
        expect(preset.transform(1), 1);
      }
    });

    test('linear is the identity', () {
      for (final t in [0.1, 0.25, 0.5, 0.75, 0.9]) {
        expect(BezierCurve.linear.transform(t), closeTo(t, 0.002));
      }
    });

    test('is monotonic for a standard ease', () {
      var previous = -1.0;
      for (var step = 0; step <= 40; step++) {
        final value = BezierCurve.easeInOut.transform(step / 40);
        expect(value, greaterThanOrEqualTo(previous - 1e-9));
        previous = value;
      }
    });

    test('ease-in starts slower than linear', () {
      expect(
        BezierCurve.easeIn.transform(0.25),
        lessThan(BezierCurve.linear.transform(0.25)),
      );
    });

    test('ease-out starts faster than linear', () {
      expect(
        BezierCurve.easeOut.transform(0.25),
        greaterThan(BezierCurve.linear.transform(0.25)),
      );
    });

    test('back-out overshoots past the target', () {
      var peak = 0.0;
      for (var step = 0; step <= 100; step++) {
        peak = peak > BezierCurve.backOut.transform(step / 100)
            ? peak
            : BezierCurve.backOut.transform(step / 100);
      }

      expect(peak, greaterThan(1.0));
      expect(BezierCurve.backOut.overshoots, isTrue);
      expect(BezierCurve.easeInOut.overshoots, isFalse);
    });

    test('back-in dips below the start', () {
      var trough = 1.0;
      for (var step = 0; step <= 100; step++) {
        final value = BezierCurve.backIn.transform(step / 100);
        if (value < trough) trough = value;
      }

      expect(trough, lessThan(0.0));
    });

    test('control x is clamped, y is not', () {
      // x outside 0..1 makes the curve a non-function of time; y outside is
      // legitimate overshoot.
      final curve = BezierCurve.ease.copyWith(x1: 5, y1: 3, x2: -2, y2: -1);

      expect(curve.x1, 1);
      expect(curve.x2, 0);
      expect(curve.y1, 3);
      expect(curve.y2, -1);
    });

    test('solves a near-vertical segment without diverging', () {
      // A control point at x=0 makes the derivative vanish, which is where
      // Newton alone fails and bisection has to take over.
      const steep = BezierCurve(x1: 0, y1: 1, x2: 0, y2: 1);

      for (var step = 0; step <= 20; step++) {
        final value = steep.transform(step / 20);
        expect(value.isFinite, isTrue);
        expect(value, greaterThanOrEqualTo(-0.001));
      }
    });

    test('round-trips through json', () {
      const curve = BezierCurve(x1: 0.34, y1: 1.56, x2: 0.64, y2: 1);

      expect(BezierCurve.fromJson(curve.toJson()), curve);
    });

    test('emits css that parses back', () {
      const curve = BezierCurve(x1: 0.25, y1: 0.1, x2: 0.25, y2: 1);
      final css = curve.toCssString();

      expect(css, 'cubic-bezier(0.25, 0.1, 0.25, 1)');
      expect(BezierCurve.tryParseCss(css), curve);
    });

    test('parses css with negative values and extra whitespace', () {
      final parsed =
          BezierCurve.tryParseCss('  cubic-bezier( 0.36 , 0 , 0.66 , -0.56 ) ');

      expect(parsed, isNotNull);
      expect(parsed!.y2, closeTo(-0.56, 0.001));
    });

    test('rejects malformed css', () {
      expect(BezierCurve.tryParseCss('ease-in-out'), isNull);
      expect(BezierCurve.tryParseCss('cubic-bezier(1, 2, 3)'), isNull);
      expect(BezierCurve.tryParseCss(''), isNull);
    });

    test('clamps x when parsing css out of range', () {
      final parsed = BezierCurve.tryParseCss('cubic-bezier(-1, 0, 2, 1)');

      expect(parsed!.x1, 0);
      expect(parsed.x2, 1);
    });
  });

  group('SpringCurve', () {
    test('starts at zero and reaches the target', () {
      for (final preset in [
        SpringCurve.gentle,
        SpringCurve.snappy,
        SpringCurve.wobbly,
        SpringCurve.bouncy,
        SpringCurve.elastic,
      ]) {
        expect(preset.transform(0), 0);
        expect(preset.transform(1), 1);
      }
    });

    test('stays finite across the whole domain for every mode', () {
      for (final mode in SpringMode.values) {
        final curve = SpringCurve(mode: mode);
        for (var step = 0; step <= 100; step++) {
          final value = curve.transform(step / 100);
          expect(
            value.isFinite,
            isTrue,
            reason: '${mode.name} produced a non-finite value at ${step / 100}',
          );
        }
      }
    });

    test('an underdamped spring overshoots', () {
      var peak = 0.0;
      for (var step = 0; step <= 200; step++) {
        final value = SpringCurve.wobbly.transform(step / 200);
        if (value > peak) peak = value;
      }

      expect(SpringCurve.wobbly.isUnderdamped, isTrue);
      expect(peak, greaterThan(1.0));
    });

    test('a critically damped spring does not overshoot', () {
      final critical = SpringCurve(
        stiffness: 100,
        damping: 2 * 10,
      );

      expect(critical.dampingRatio, closeTo(1.0, 0.001));
      for (var step = 0; step <= 200; step++) {
        expect(critical.transform(step / 200), lessThanOrEqualTo(1.0001));
      }
    });

    test('an overdamped spring crawls in without oscillating', () {
      const overdamped = SpringCurve(stiffness: 100, damping: 80);

      expect(overdamped.isUnderdamped, isFalse);
      expect(overdamped.dampingRatio, greaterThan(1));
      for (var step = 0; step <= 200; step++) {
        expect(overdamped.transform(step / 200), lessThanOrEqualTo(1.0001));
      }
    });

    test('bounce crosses the target more than once', () {
      // This is the property a cubic bezier cannot express at any control-point
      // placement, and the reason spring is a separate mode.
      const curve = SpringCurve(mode: SpringMode.bounce, bounces: 3);
      var crossings = 0;
      var previous = curve.transform(0);

      for (var step = 1; step <= 400; step++) {
        final value = curve.transform(step / 400);
        if ((previous < 1 && value >= 1) || (previous >= 1 && value < 1)) {
          crossings++;
        }
        previous = value;
      }

      expect(crossings, greaterThan(1));
    });

    test('more bounces produce more direction changes', () {
      int directionChanges(int bounces) {
        final curve = SpringCurve(mode: SpringMode.bounce, bounces: bounces);
        var changes = 0;
        var previousDelta = 0.0;
        var previous = curve.transform(0);

        for (var step = 1; step <= 400; step++) {
          final value = curve.transform(step / 400);
          final delta = value - previous;
          if (previousDelta != 0 && delta.sign != previousDelta.sign) {
            changes++;
          }
          if (delta != 0) previousDelta = delta;
          previous = value;
        }
        return changes;
      }

      expect(directionChanges(4), greaterThan(directionChanges(2)));
    });

    test('critical damping is derived from stiffness and mass', () {
      const curve = SpringCurve(stiffness: 400, mass: 4);

      // 2 * sqrt(400 * 4) = 80
      expect(curve.criticalDamping, closeTo(80, 0.001));
    });

    test('parameters are clamped so the solver cannot divide by zero', () {
      final curve = SpringCurve.gentle.copyWith(
        stiffness: 0,
        damping: 0,
        mass: 0,
        bounces: 99,
      );

      expect(curve.stiffness, greaterThan(0));
      expect(curve.damping, greaterThan(0));
      expect(curve.mass, greaterThan(0));
      expect(curve.bounces, lessThanOrEqualTo(8));
      expect(curve.transform(0.5).isFinite, isTrue);
    });

    test('round-trips through json', () {
      const curve = SpringCurve(
        stiffness: 260,
        damping: 18,
        mass: 1.5,
        mode: SpringMode.elastic,
        bounces: 5,
      );

      expect(SpringCurve.fromJson(curve.toJson()), curve);
    });

    test('an unknown mode name degrades to spring', () {
      expect(SpringMode.fromName('jelly'), SpringMode.spring);
      expect(SpringMode.fromName(null), SpringMode.spring);
    });
  });

  group('EasingCurve', () {
    test('bezier round-trips through the sealed wrapper', () {
      const easing = BezierEasing(BezierCurve.backOut);

      final decoded = EasingCurve.fromJson(easing.toJson());

      expect(decoded, easing);
      expect(decoded.kind, BezierEasing.kindName);
    });

    test('spring round-trips through the sealed wrapper', () {
      const easing = SpringEasing(SpringCurve.bouncy);

      final decoded = EasingCurve.fromJson(easing.toJson());

      expect(decoded, easing);
      expect(decoded.kind, SpringEasing.kindName);
    });

    test('an unknown kind degrades to a bezier rather than throwing', () {
      final decoded = EasingCurve.fromJson(const {'k': 'perlin'});

      expect(decoded, isA<BezierEasing>());
    });

    test('both kinds evaluate through the same interface', () {
      const curves = <EasingCurve>[
        BezierEasing(BezierCurve.easeInOut),
        SpringEasing(SpringCurve.bouncy),
      ];

      for (final curve in curves) {
        expect(curve.transform(0), 0);
        expect(curve.transform(1), 1);
        expect(curve.transform(0.5).isFinite, isTrue);
      }
    });
  });

  group('CurvePreset', () {
    test('every preset has a unique name', () {
      final names = CurvePreset.all.map((preset) => preset.name).toList();

      expect(names.toSet(), hasLength(names.length));
    });

    test('groups are returned in declaration order without duplicates', () {
      final groups = CurvePreset.groups;

      expect(groups, ['Basic', 'Sharp', 'Overshoot', 'Spring']);
    });

    test('every group has at least two presets', () {
      for (final group in CurvePreset.groups) {
        expect(CurvePreset.inGroup(group).length, greaterThanOrEqualTo(2));
      }
    });

    test('every preset produces a usable curve', () {
      for (final preset in CurvePreset.all) {
        expect(preset.curve.transform(0), 0, reason: preset.name);
        expect(preset.curve.transform(1), 1, reason: preset.name);
        for (var step = 0; step <= 20; step++) {
          expect(
            preset.curve.transform(step / 20).isFinite,
            isTrue,
            reason: '${preset.name} is non-finite',
          );
        }
      }
    });

    test('the spring group holds spring curves and the rest hold beziers', () {
      for (final preset in CurvePreset.all) {
        if (preset.group == 'Spring') {
          expect(preset.curve, isA<SpringEasing>(), reason: preset.name);
        } else {
          expect(preset.curve, isA<BezierEasing>(), reason: preset.name);
        }
      }
    });
  });
}
