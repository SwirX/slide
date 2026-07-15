import 'package:flutter_test/flutter_test.dart';

import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/keyframe.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/controllers/timeline_controller.dart';

/// Regression coverage for keyframe dragging: rapid pointer events (with
/// stale bases between rebuilds) must never drop, cross or perfectly stack
/// frames - a stacked pair renders at one x and buries its twin forever.
void main() {
  late Slide slide;
  late TimelineController c;

  setUp(() {
    slide = Slide(id: 's', title: 't', elements: [
      TextElement(id: 'a', text: 'x', boundingBox: [0, 0, 10, 10]),
    ]);
    slide.animations.add(ElementAnimation(
      id: 'an',
      targetElementId: 'a',
      durationMs: 600,
      tracks: [
        AnimationTrack(property: 'opacity', keyframes: const [
          Keyframe(timeMs: 0, value: 0),
          Keyframe(timeMs: 300, value: 0.5),
          Keyframe(timeMs: 600, value: 1),
        ]),
      ],
    ));
    c = TimelineController(
      slideOf: () => slide,
      mutate: (m, {coalesceKey}) => m(),
      elementOf: (_) => slide.elements.first,
    );
  });

  List<Keyframe> frames() => slide.animations.first.tracks.first.keyframes;

  void expectNoTies() {
    final times = frames().map((k) => k.timeMs).toList()..sort();
    for (var i = 1; i < times.length; i++) {
      expect(times[i] - times[i - 1], greaterThanOrEqualTo(1.0),
          reason: 'frames tied at ${times[i - 1]}ms');
    }
  }

  test('rapid drag right keeps three separated frames', () {
    var base = 300.0; // what the panel closure captured
    for (var e = 0; e < 40; e++) {
      c.moveKeyframe('an', 'opacity', 1, base + 6 / 0.14);
      final fresh = frames().where((k) => k.value == 0.5).first;
      // The panel rebuild lags some events, so bases can be stale.
      if (e % 3 != 0) base = fresh.timeMs;
      expect(frames().length, 3, reason: 'event $e dropped a frame');
    }
    expectNoTies();
  });

  test('violent drags in both directions keep frames apart', () {
    for (var e = 0; e < 25; e++) {
      c.moveKeyframe('an', 'opacity', 1, 300.0 + (e.isEven ? 1 : -1) * e * 500);
      expect(frames().length, 3);
    }
    final middle = frames().where((k) => k.value == 0.5).single.timeMs;
    expect(middle, greaterThanOrEqualTo(1.0));
    expect(middle, lessThanOrEqualTo(599.0));
    expectNoTies();
  });

  test('dragging an end frame cannot cross its neighbour', () {
    c.moveKeyframe('an', 'opacity', 2, 0);
    final last = frames().reduce((a, b) => a.timeMs > b.timeMs ? a : b);
    expect(last.timeMs, lessThanOrEqualTo(600));
    expectNoTies();

    c.moveKeyframe('an', 'opacity', 0, 100000);
    final first = frames().reduce((a, b) => a.timeMs < b.timeMs ? a : b);
    expect(first.timeMs, lessThan(
        frames().reduce((a, b) => a.timeMs > b.timeMs ? a : b).timeMs));
    expectNoTies();
  });
}
