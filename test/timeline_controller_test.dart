import 'package:flutter_test/flutter_test.dart';

import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/keyframe.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/controllers/timeline_controller.dart';

void main() {
  late Slide slide;
  late TimelineController controller;

  TextElement makeText(String id, {double x = 10}) => TextElement.plain(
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
          Keyframe(timeMs: 0, value: 0),
          Keyframe(timeMs: 600, value: 1),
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
          keyframes: [Keyframe(timeMs: 0, value: 0)],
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

  test('addClipFor creates a blank clip for unanimated elements', () {
    final id = controller.addClipFor('b');
    expect(id, isNotNull);
    final anim = slide.animations.firstWhere((a) => a.id == id);
    expect(anim.targetElementId, 'b');
    expect(anim.tracks, isEmpty);
    expect(controller.selectedAnimId, id);
  });

  test('addClipFor reuses the existing clip instead of duplicating', () {
    expect(controller.addClipFor('a'), 'anim1');
    expect(slide.animations.length, 1);
  });

  test('property labels are human readable', () {
    expect(TimelineController.propertyLabel('x'), 'Position X');
    expect(TimelineController.propertyLabel('y'), 'Position Y');
    expect(TimelineController.propertyLabel('width'), 'Width');
    expect(TimelineController.propertyLabel('height'), 'Height');
    expect(TimelineController.propertyLabel('cornerRadius'), 'Corner radius');
    expect(TimelineController.propertyLabel('fillColor'), 'Fill color');
  });

  test('keyAllProperties seeds every property at the playhead', () {    controller
      ..visible = true
      ..seek(240);
    controller.keyAllProperties('anim1');
    final anim =
        slide.animations.firstWhere((a) => a.id == 'anim1');
    final expected = {
      ...TimelineController.numericProperties,
      ...TimelineController.colorProperties,
    };
    expect(anim.tracks.map((t) => t.property).toSet(), expected);
    for (final t in anim.tracks.where((t) => t.property != 'opacity')) {
      expect(t.keyframes.single.timeMs, 240);
    }
    // A second run at another time writes a new column instead of stacking.
    controller.seek(100);
    controller.keyAllProperties('anim1');
    final refreshed =
        slide.animations.firstWhere((a) => a.id == 'anim1');
    final x = refreshed.tracks.firstWhere((t) => t.property == 'x');
    expect(x.keyframes.length, 2);
    expect(x.keyframes.first.timeMs, 100);
  });

  group('auto-keyframing', () {
    void editElement(String id, Element replacement) {
      final index = slide.elements.indexWhere((e) => e.id == id);
      slide.elements[index] = replacement;
    }

    test('writes tracked properties edited under the playhead', () {
      controller
        ..visible = true
        ..seek(0);
      controller.addTrack('anim1', 'x'); // seeded capturing x = 10
      controller.seek(300);
      editElement('a', makeText('a', x: 90));
      controller.elementEdited('a', {'x'});
      final track = slide.animations.first.tracks
          .firstWhere((t) => t.property == 'x');
      expect(track.keyframes.length, 2);
      expect(track.keyframes.last.timeMs, 300);
      expect(track.keyframes.last.value, 90);
      // Untouched tracks keep their frames.
      final opacity = slide.animations.first.tracks
          .firstWhere((t) => t.property == 'opacity');
      expect(opacity.keyframes.length, 2);
    });

    test('replaces an existing frame instead of stacking a twin', () {
      controller
        ..visible = true
        ..seek(0);
      slide.elements[0] = makeText('a').copyWith(opacity: 0.25);
      controller.elementEdited('a', {'opacity'});
      final opacity = slide.animations.first.tracks
          .firstWhere((t) => t.property == 'opacity');
      expect(opacity.keyframes.length, 2);
      expect(opacity.keyframes.first.timeMs, 0);
      expect(opacity.keyframes.first.value, 0.25);
    });

    test('ignores properties without a track', () {
      controller
        ..visible = true
        ..seek(300);
      editElement('a', makeText('a', x: 90));
      controller.elementEdited('a', {'width'});
      expect(
        slide.animations.first.tracks.where((t) => t.property == 'width'),
        isEmpty,
      );
    });

    test('ignores edits when the playhead sits outside the clip', () {
      controller
        ..visible = true
        ..seek(700); // anim1 spans 0..600
      editElement('a', makeText('a', x: 90));
      controller.elementEdited('a', {'x'});
      expect(
        slide.animations.first.tracks.where((t) => t.property == 'x'),
        isEmpty,
      );
    });

    test('ignores edits while hidden, playing, or auto-key is off', () {
      editElement('a', makeText('a', x: 90));

      controller.visible = false;
      controller.seek(300);
      controller.elementEdited('a', {'x'});
      expect(slide.animations.first.tracks.length, 1);

      controller
        ..visible = true
        ..playing = true;
      controller.elementEdited('a', {'x'});
      expect(slide.animations.first.tracks.length, 1);

      controller.playing = false;
      controller.toggleAutoKey();
      controller.elementEdited('a', {'x'});
      expect(slide.animations.first.tracks.length, 1);
    });
  });

  group('multi keyframe selection', () {
    AnimationTrack track(String property) => slide.animations.first
        .tracks.firstWhere((t) => t.property == property);

    test('click selects one, shift-click toggles into the set', () {
      controller.selectSingleKf('anim1', 'opacity', 0);
      expect(controller.selectedKfIds.length, 1);
      expect(
          controller.selectedKfIds, contains(track('opacity').keyframes[0].id));

      controller.toggleKfInSelection('anim1', 'opacity', 1);
      expect(controller.selectedKfIds.length, 2);

      // Toggling again removes it.
      controller.toggleKfInSelection('anim1', 'opacity', 1);
      expect(controller.selectedKfIds.length, 1);
    });

    test('marquee range picks every frame under the band', () {
      controller.seek(0);
      controller.addTrack('anim1', 'x'); // one frame at 0
      controller.selectKfsInRange(-10, 10);
      // opacity @0 plus the fresh x @0.
      expect(controller.selectedKfIds.length, 2);
    });

    test('copy then paste clones frames anchored at the playhead', () {
      controller.selectSingleKf('anim1', 'opacity', 0);
      controller.toggleKfInSelection('anim1', 'opacity', 1);
      expect(controller.copySelectedKfs(), isTrue);

      controller.seek(300);
      final written = controller.pasteKfs();
      expect(written, 2);
      final kfs = track('opacity').keyframes;
      // 0ms frame lands at 300; the 600ms clone clamps back onto the
      // existing end frame instead of stacking a twin.
      expect(kfs.length, 3);
      expect(kfs.where((k) => k.timeMs == 300).length, 1);
      expect(controller.kfSelectionCount, 2);
    });

    test('dragging a selection moves all its members within bounds', () {
      controller.seek(0);
      controller.addTrack('anim1', 'x'); // frame @0
      controller.selectSingleKf('anim1', 'x', 0);
      controller.toggleKfInSelection('anim1', 'opacity', 0);
      controller.moveSelectedKfs(200);
      expect(track('x').keyframes[0].timeMs, 200);
      expect(track('opacity').keyframes[0].timeMs, 200);
      // Unselected frames stay put.
      expect(track('opacity').keyframes[1].timeMs, 600);
    });

    test('delete drops selected frames and empty tracks', () {
      controller.selectSingleKf('anim1', 'opacity', 0);
      controller.toggleKfInSelection('anim1', 'opacity', 1);
      controller.deleteSelectedKfs();
      expect(slide.animations.first.tracks, isEmpty);
      expect(controller.selectedKfIds, isEmpty);
    });
  });

  group('changedAnimatableProperties', () {
    test('reports exactly the values that moved', () {
      final a = TextElement.plain(id: 'a', text: 'hi', boundingBox: [10, 20, 100, 40]);
      final b = TextElement.plain(
        id: 'a',
        text: 'hi',
        boundingBox: [12, 20, 100, 44],
        rotation: 5,
        fillColorHex: '#FF0000',
      );
      expect(
        TimelineController.changedAnimatableProperties(a, b),
        {'x', 'height', 'rotation', 'fillColor'},
      );
    });

    test('empty for identical or missing elements', () {
      final a = TextElement.plain(id: 'a', text: 'hi');
      expect(TimelineController.changedAnimatableProperties(a, a), isEmpty);
      expect(
        TimelineController.changedAnimatableProperties(null, a),
        isEmpty,
      );
      expect(
        TimelineController.changedAnimatableProperties(a, null),
        isEmpty,
      );
    });
  });
}
