import 'package:flutter_test/flutter_test.dart';

import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/keyframe.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/controllers/timeline_controller.dart';

void main() {
  late Slide slide;
  late TimelineController controller;

  TextElement makeText(String id, {double x = 10}) => TextElement(
        id: id,
        text: 'hi',
        boundingBox: [x, 20, 100, 40],
      );

  setUp(() {
    slide = Slide(
      id: 's1',
      title: 'Slide',
      elements: [
        makeText('a'),
        ShapeElement(id: 'b', shapeType: 'circle', boundingBox: [0, 0, 50, 50]),
      ],
    );
    slide.animations.add(ElementAnimation(
      id: 'anim1',
      targetElementId: 'a',
      durationMs: 600,
      tracks: [
        AnimationTrack(property: 'opacity', keyframes: [
          const Keyframe(timeMs: 0, value: 0),
          const Keyframe(timeMs: 600, value: 1),
        ]),
      ],
    ));
    controller = TimelineController(
      slideOf: () => slide,
      mutate: (mutation, {coalesceKey}) => mutation(),
      elementOf: (id) =>
          slide.elements.where((e) => e.id == id).firstOrNull,
    );
  });

  test('rows schedule clips ordered by start', () {
    slide.animations.add(ElementAnimation(
      id: 'anim2',
      targetElementId: 'b',
      trigger: AnimationTrigger.afterPrevious,
      durationMs: 200,
      tracks: [
        AnimationTrack(
          property: 'x',
          keyframes: [const Keyframe(timeMs: 0, value: 0)],
        ),
      ],
    ));
    final rows = controller.rows();
    expect(rows.first.anim.id, 'anim1');
    expect(rows.last.startMs, 600);
    expect(controller.totalMs, greaterThanOrEqualTo(800));
  });

  test('addTrack seeds a keyframe capturing the live element pose', () {
    controller.seek(300);
    controller.addTrack('anim1', 'y');
    final anim =
        slide.animations.firstWhere((a) => a.id == 'anim1');
    final track = anim.tracks.firstWhere((t) => t.property == 'y');
    expect(track.keyframes.single.value, 20); // element y
  });

  test('moveKeyframe clamps between neighbours and stays in clip', () {
    controller.moveKeyframe('anim1', 'opacity', 1, -9999);
    var track = slide.animations.first.tracks.first;
    expect(track.keyframes[1].timeMs, greaterThanOrEqualTo(0));
    expect(track.keyframes[1].timeMs, lessThanOrEqualTo(600));

    controller.moveKeyframe('anim1', 'opacity', 0, 5000);
    track = slide.animations.first.tracks.first;
    expect(track.keyframes[0].timeMs, lessThan(1));
  });

  test('deleteKeyframe drops empty tracks entirely', () {
    controller.deleteKeyframe('anim1', 'opacity', 0);
    controller.deleteKeyframe('anim1', 'opacity', 0);
    expect(slide.animations.first.tracks, isEmpty);
  });

  test('moveClip re-bases trigger to an absolute delay', () {
    controller.moveClip('anim1', 1250);
    final anim = slide.animations.first;
    expect(anim.trigger, AnimationTrigger.onSlideStart);
    expect(anim.delayMs, 1250);
    expect(controller.scheduledStartOf(anim) + anim.delayMs, 1250);
  });

  test('resizeClip refuses durations below the last keyframe', () {
    controller.resizeClip('anim1', 10);
    expect(slide.animations.first.durationMs, greaterThanOrEqualTo(620));
  });

  test('setKeyframeEasing patches the right frame', () {
    controller.setKeyframeEasing('anim1', 'opacity', 1, 'snappy');
    final kfs = slide.animations.first.tracks.first.keyframes;
    expect(kfs[1].easingId, 'snappy');
    expect(kfs[0].easingId, 'linear');
  });
}
