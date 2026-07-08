import 'package:flutter_test/flutter_test.dart';
import 'package:slide/document/models/animation_evaluator.dart';
import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/keyframe.dart';

void main() {
  group('AnimationEvaluator.numberAt', () {
    test('holds first and last values outside the track window', () {
      final track = AnimationTrack(property: 'x', keyframes: [
        const Keyframe(timeMs: 100, value: 10),
        const Keyframe(timeMs: 300, value: 30),
      ]);
      expect(AnimationEvaluator.numberAt(track, 0), 10);
      expect(AnimationEvaluator.numberAt(track, 999), 30);
    });

    test('linear easing interpolates proportionally', () {
      final track = AnimationTrack(property: 'x', keyframes: [
        const Keyframe(timeMs: 0, value: 0, easingId: 'linear'),
        const Keyframe(timeMs: 200, value: 100, easingId: 'linear'),
      ]);
      expect(AnimationEvaluator.numberAt(track, 50), closeTo(25, 0.5));
    });

    test('easeIn starts slower than linear at the quarter mark', () {
      final track = AnimationTrack(property: 'x', keyframes: [
        const Keyframe(timeMs: 0, value: 0, easingId: 'linear'),
        const Keyframe(timeMs: 200, value: 100, easingId: 'easeIn'),
      ]);
      expect(AnimationEvaluator.numberAt(track, 50), lessThan(20));
    });

    test('unsorted input is handled by sorting frames by time', () {
      final track = AnimationTrack(property: 'x', keyframes: [
        const Keyframe(timeMs: 300, value: 30, easingId: 'linear'),
        const Keyframe(timeMs: 0, value: 0, easingId: 'linear'),
      ]);
      expect(AnimationEvaluator.numberAt(track, 150), closeTo(15, 0.5));
    });
  });

  group('AnimationEvaluator.colorAt', () {
    test('lerps between hex colors mid-segment', () {
      final track = AnimationTrack(property: 'fillColor', keyframes: [
        const Keyframe(timeMs: 0, value: 0, colorHex: '#000000'),
        const Keyframe(timeMs: 100, value: 0, colorHex: '#FFFFFF',
            easingId: 'linear'),
      ]);
      final mid = AnimationEvaluator.colorAt(track, 50)!;
      expect(mid.toUpperCase(), contains('808080'));
    });

    test('returns endpoints exactly outside the window', () {
      final track = AnimationTrack(property: 'fillColor', keyframes: [
        const Keyframe(timeMs: 0, value: 0, colorHex: '#FF0000'),
        const Keyframe(timeMs: 100, value: 0, colorHex: '#00FF00'),
      ]);
      expect(AnimationEvaluator.colorAt(track, -5), '#FF0000');
      expect(AnimationEvaluator.colorAt(track, 500), '#00FF00');
    });
  });

  test('element animations round-trip through JSON', () {
    const anim = ElementAnimation(
      id: 'a1',
      targetElementId: 'el7',
      trigger: AnimationTrigger.afterPrevious,
      delayMs: 120,
      durationMs: 800,
      tracks: [
        AnimationTrack(property: 'opacity', keyframes: [
          Keyframe(timeMs: 0, value: 0, easingId: 'easeOut'),
          Keyframe(timeMs: 400, value: 1, easingId: 'overshoot'),
        ]),
      ],
    );
    final back = ElementAnimation.fromJson(
        Map<String, dynamic>.from(anim.toJson()));
    expect(back.id, 'a1');
    expect(back.trigger, AnimationTrigger.afterPrevious);
    expect(back.delayMs, 120);
    expect(back.tracks.single.property, 'opacity');
    expect(back.tracks.single.keyframes[1].easingId, 'overshoot');
  });
}
