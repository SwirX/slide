import 'package:flutter_test/flutter_test.dart';
import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/keyframe.dart';
import 'package:slide/document/models/slide_timeline.dart';

ElementAnimation _anim(String id, String target, AnimationTrigger trigger,
        {int delay = 0, int duration = 100}) =>
    ElementAnimation(
      id: id,
      targetElementId: target,
      trigger: trigger,
      delayMs: delay,
      durationMs: duration,
      tracks: [
        AnimationTrack(property: 'opacity', keyframes: [
          const Keyframe(timeMs: 0, value: 0, easingId: 'linear'),
          Keyframe(timeMs: duration.toDouble(), value: 1, easingId: 'linear'),
        ]),
      ],
    );

void main() {
  test('onSlideStart and afterPrevious chain sequentially', () {
    final tl = SlideTimeline.build([
      _anim('a', 'e1', AnimationTrigger.onSlideStart),
      _anim('b', 'e2', AnimationTrigger.afterPrevious),
    ]);
    expect(tl.scheduled[0].startMs, 0);
    expect(tl.scheduled[1].startMs, 100);
    expect(tl.totalMs, 200);
  });

  test('withPrevious shares the previous start', () {
    final tl = SlideTimeline.build([
      _anim('a', 'e1', AnimationTrigger.onSlideStart),
      _anim('b', 'e2', AnimationTrigger.withPrevious),
    ]);
    expect(tl.scheduled[1].startMs, 0);
  });

  test('onClick animations stay out of the auto schedule', () {
    final tl = SlideTimeline.build(
        [_anim('c', 'e1', AnimationTrigger.onClick)],
        includeOnClick: false);
    expect(tl.scheduled, isEmpty);
  });

  test('statesAt interpolates opacity inside the window only', () {
    final tl = SlideTimeline.build([_anim('a', 'e1',
        AnimationTrigger.onSlideStart)]);
    final early = tl.statesAt(50)['e1'];
    expect(early!.opacity, closeTo(0.5, 0.01));
    final done = tl.statesAt(150);
    expect(done.containsKey('e1'), isFalse,
        reason: 'finished animations release their overrides');
  });
}
