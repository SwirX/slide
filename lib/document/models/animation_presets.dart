import 'package:slide/document/models/keyframe.dart';

/// A named starting point for new animations: builds tracks relative to an
/// element's final box so the same preset works on any element size.
class AnimationPreset {
  final String id;
  final String label;
  final List<AnimationTrack> Function(List<double> box) build;

  const AnimationPreset(this.id, this.label, this.build);
}

// Not const: preset builders close over the target element's box.
final List<AnimationPreset> kAnimationPresets = [
  AnimationPreset('fadeIn', 'Fade In', (box) => [
        AnimationTrack(property: 'opacity', keyframes: [
          Keyframe(timeMs: 0, value: 0, easingId: 'easeOut'),
          Keyframe(timeMs: 500, value: 1, easingId: 'easeOut'),
        ]),
      ]),
  AnimationPreset('fadeOut', 'Fade Out', (box) => [
        AnimationTrack(property: 'opacity', keyframes: [
          Keyframe(timeMs: 0, value: 1, easingId: 'easeIn'),
          Keyframe(timeMs: 500, value: 0, easingId: 'easeIn'),
        ]),
      ]),
  AnimationPreset('riseIn', 'Rise In', (box) => [
        AnimationTrack(property: 'opacity', keyframes: [
          Keyframe(timeMs: 0, value: 0, easingId: 'easeOut'),
          Keyframe(timeMs: 120, value: 1, easingId: 'easeOut'),
        ]),
        AnimationTrack(property: 'y', keyframes: [
          Keyframe(
              timeMs: 0,
              value: box[1] + 60,
              easingId: 'easeOut'),
          Keyframe(timeMs: 500, value: box[1], easingId: 'easeOut'),
        ]),
      ]),
  AnimationPreset('flyInLeft', 'Fly In Left', (box) => [
        AnimationTrack(property: 'x', keyframes: [
          Keyframe(timeMs: 0, value: box[0] - box[2] - 80, easingId: 'snappy'),
          Keyframe(timeMs: 600, value: box[0], easingId: 'snappy'),
        ]),
      ]),
  AnimationPreset('flyInRight', 'Fly In Right', (box) => [
        AnimationTrack(property: 'x', keyframes: [
          Keyframe(timeMs: 0, value: box[0] + box[2] + 80, easingId: 'snappy'),
          Keyframe(timeMs: 600, value: box[0], easingId: 'snappy'),
        ]),
      ]),
  AnimationPreset('dropFromTop', 'Drop From Top', (box) => [
        AnimationTrack(property: 'y', keyframes: [
          Keyframe(timeMs: 0, value: box[1] - 160, easingId: 'overshoot'),
          Keyframe(timeMs: 650, value: box[1], easingId: 'overshoot'),
        ]),
      ]),
  AnimationPreset('zoomIn', 'Zoom In', (box) => [
        AnimationTrack(property: 'width', keyframes: [
          Keyframe(
              timeMs: 0,
              value: (box[2] * 0.2).clamp(4, double.infinity),
              easingId: 'snappy'),
          Keyframe(timeMs: 550, value: box[2], easingId: 'snappy'),
        ]),
        AnimationTrack(property: 'height', keyframes: [
          Keyframe(
              timeMs: 0,
              value: (box[3] * 0.2).clamp(4, double.infinity),
              easingId: 'snappy'),
          Keyframe(timeMs: 550, value: box[3], easingId: 'snappy'),
        ]),
      ]),
  AnimationPreset('shrinkToFit', 'Shrink To Fit', (box) => [
        AnimationTrack(property: 'width', keyframes: [
          Keyframe(timeMs: 0, value: box[2] * 2.2, easingId: 'easeOut'),
          Keyframe(timeMs: 550, value: box[2], easingId: 'easeOut'),
        ]),
        AnimationTrack(property: 'height', keyframes: [
          Keyframe(timeMs: 0, value: box[3] * 2.2, easingId: 'easeOut'),
          Keyframe(timeMs: 550, value: box[3], easingId: 'easeOut'),
        ]),
      ]),
  AnimationPreset('spinIn', 'Spin In', (box) => [
        AnimationTrack(property: 'rotation', keyframes: [
          Keyframe(timeMs: 0, value: -3.14159, easingId: 'easeInOut'),
          Keyframe(timeMs: 700, value: 0, easingId: 'easeInOut'),
        ]),
      ]),
];

