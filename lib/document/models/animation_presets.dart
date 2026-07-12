import 'package:slide/document/models/keyframe.dart';

/// Grouping used by the animate panel so related motions read at a glance.
enum PresetCategory { enter, exit, emphasis }

/// Tiny motion glyphs drawn by the preset browser tiles.
enum PresetGlyph {
  fade,
  rise,
  flyLeft,
  flyRight,
  drop,
  zoom,
  spin,
  bounce,
  wipe,
  fall,
  shrink,
  pulse,
  shake,
  wobble,
  blink,
  nudge,
}

/// A named starting point for new animations: builds tracks relative to an
/// element's final box so the same preset works on any element size.
/// Rotation tracks are expressed in degrees, matching element.rotation.
class AnimationPreset {
  final String id;
  final String label;
  final PresetCategory category;
  final int durationMs;
  final PresetGlyph glyph;
  final List<AnimationTrack> Function(List<double> box) build;

  const AnimationPreset(
    this.id,
    this.label,
    this.category, {
    required this.durationMs,
    required this.glyph,
    required this.build,
  });
}

double _deg(double radians) => radians * 180 / 3.141592653589793;

const double _pi = 3.141592653589793;

final List<AnimationPreset> kAnimationPresets = [
  // ------------------------------------------------------------- Enter
  AnimationPreset('fadeIn', 'Fade In', PresetCategory.enter,
      durationMs: 420, glyph: PresetGlyph.fade, build: (box) => [
        _track('opacity', [
          _kf(0, 0, 'easeOut'),
          _kf(420, 1, 'easeOut'),
        ]),
      ]),
  AnimationPreset('riseIn', 'Rise In', PresetCategory.enter,
      durationMs: 520, glyph: PresetGlyph.rise, build: (box) => [
        _track('opacity', [
          _kf(0, 0),
          _kf(160, 1, 'easeOut'),
        ]),
        _track('y', [
          _kf(0, box[1] + 56),
          _kf(520, box[1], 'easeOut'),
        ]),
      ]),
  AnimationPreset('flyInLeft', 'Fly In Left', PresetCategory.enter,
      durationMs: 560, glyph: PresetGlyph.flyLeft, build: (box) => [
        _track('x', [
          _kf(0, box[0] - box[2] - 90),
          _kf(560, box[0], 'snappy'),
        ]),
      ]),
  AnimationPreset('flyInRight', 'Fly In Right', PresetCategory.enter,
      durationMs: 560, glyph: PresetGlyph.flyRight, build: (box) => [
        _track('x', [
          _kf(0, box[0] + box[2] + 90),
          _kf(560, box[0], 'snappy'),
        ]),
      ]),
  AnimationPreset('dropIn', 'Drop In', PresetCategory.enter,
      durationMs: 620, glyph: PresetGlyph.drop, build: (box) => [
        _track('opacity', [_kf(0, 0), _kf(90, 1)]),
        _track('y', [
          _kf(0, box[1] - 170),
          _kf(620, box[1], 'overshoot'),
        ]),
      ]),
  AnimationPreset('bounceIn', 'Bounce In', PresetCategory.enter,
      durationMs: 700, glyph: PresetGlyph.bounce, build: (box) => [
        _track('y', [
          _kf(0, box[1] - 220),
          _kf(700, box[1], 'bouncy'),
        ]),
        _track('opacity', [_kf(0, 0), _kf(120, 1)]),
      ]),
  AnimationPreset('zoomIn', 'Zoom In', PresetCategory.enter,
      durationMs: 480, glyph: PresetGlyph.zoom, build: (box) => [
        _track('width', [
          _kf(0, (box[2] * 0.16).clamp(4, double.infinity)),
          _kf(480, box[2], 'snappy'),
        ]),
        _track('height', [
          _kf(0, (box[3] * 0.16).clamp(4, double.infinity)),
          _kf(480, box[3], 'snappy'),
        ]),
        _track('opacity', [_kf(0, 0), _kf(140, 1)]),
      ]),
  AnimationPreset('stretchIn', 'Stretch In', PresetCategory.enter,
      durationMs: 430, glyph: PresetGlyph.wipe, build: (box) => [
        _track('width', [
          _kf(0, 2),
          _kf(430, box[2], 'easeOut'),
        ]),
        _track('x', [
          _kf(0, box[0]),
          _kf(430, box[0], 'linear'),
        ]),
      ]),
  AnimationPreset('spinIn', 'Spin In', PresetCategory.enter,
      durationMs: 640, glyph: PresetGlyph.spin, build: (box) => [
        _track('rotation', [
          _kf(0, -_deg(_pi)),
          _kf(640, 0, 'easeInOut'),
        ]),
        _track('opacity', [_kf(0, 0), _kf(200, 1)]),
      ]),

  // -------------------------------------------------------------- Exit
  AnimationPreset('fadeOut', 'Fade Out', PresetCategory.exit,
      durationMs: 360, glyph: PresetGlyph.fade, build: (box) => [
        _track('opacity', [
          _kf(0, 1),
          _kf(360, 0, 'easeIn'),
        ]),
      ]),
  AnimationPreset('fallAway', 'Fall Away', PresetCategory.exit,
      durationMs: 520, glyph: PresetGlyph.fall, build: (box) => [
        _track('opacity', [
          _kf(0, 1),
          _kf(380, 1),
          _kf(520, 0, 'easeIn'),
        ]),
        _track('y', [
          _kf(0, box[1]),
          _kf(520, box[1] + 90, 'easeIn'),
        ]),
      ]),
  AnimationPreset('flyOutLeft', 'Fly Out Left', PresetCategory.exit,
      durationMs: 460, glyph: PresetGlyph.flyLeft, build: (box) => [
        _track('x', [
          _kf(0, box[0]),
          _kf(460, box[0] - box[2] - 90, 'easeIn'),
        ]),
      ]),
  AnimationPreset('flyOutRight', 'Fly Out Right', PresetCategory.exit,
      durationMs: 460, glyph: PresetGlyph.flyRight, build: (box) => [
        _track('x', [
          _kf(0, box[0]),
          _kf(460, box[0] + box[2] + 90, 'easeIn'),
        ]),
      ]),
  AnimationPreset('shrinkOut', 'Shrink Out', PresetCategory.exit,
      durationMs: 420, glyph: PresetGlyph.shrink, build: (box) => [
        _track('width', [
          _kf(0, box[2]),
          _kf(420, (box[2] * 0.12).clamp(4, double.infinity), 'easeIn'),
        ]),
        _track('height', [
          _kf(0, box[3]),
          _kf(420, (box[3] * 0.12).clamp(4, double.infinity), 'easeIn'),
        ]),
        _track('opacity', [
          _kf(0, 1),
          _kf(320, 1),
          _kf(420, 0),
        ]),
      ]),
  AnimationPreset('spinOut', 'Spin Out', PresetCategory.exit,
      durationMs: 520, glyph: PresetGlyph.spin, build: (box) => [
        _track('rotation', [
          _kf(0, 0),
          _kf(520, _deg(_pi), 'easeIn'),
        ]),
        _track('opacity', [
          _kf(0, 1),
          _kf(340, 1),
          _kf(520, 0),
        ]),
      ]),

  // ---------------------------------------------------------- Emphasis
  AnimationPreset('pulse', 'Pulse', PresetCategory.emphasis,
      durationMs: 560, glyph: PresetGlyph.pulse, build: (box) => [
        _track('width', [
          _kf(0, box[2]),
          _kf(280, box[2] * 1.09, 'easeInOut'),
          _kf(560, box[2], 'easeInOut'),
        ]),
        _track('height', [
          _kf(0, box[3]),
          _kf(280, box[3] * 1.09, 'easeInOut'),
          _kf(560, box[3], 'easeInOut'),
        ]),
        _track('x', [
          _kf(0, box[0]),
          _kf(280, box[0] - box[2] * 0.045, 'easeInOut'),
          _kf(560, box[0], 'easeInOut'),
        ]),
        _track('y', [
          _kf(0, box[1]),
          _kf(280, box[1] - box[3] * 0.045, 'easeInOut'),
          _kf(560, box[1], 'easeInOut'),
        ]),
      ]),
  AnimationPreset('shake', 'Shake', PresetCategory.emphasis,
      durationMs: 520, glyph: PresetGlyph.shake, build: (box) => [
        _track('x', [
          _kf(0, box[0]),
          _kf(70, box[0] - 11, 'linear'),
          _kf(150, box[0] + 11, 'linear'),
          _kf(230, box[0] - 7, 'linear'),
          _kf(310, box[0] + 7, 'linear'),
          _kf(390, box[0] - 3, 'linear'),
          _kf(520, box[0], 'linear'),
        ]),
      ]),
  AnimationPreset('wobble', 'Wobble', PresetCategory.emphasis,
      durationMs: 640, glyph: PresetGlyph.wobble, build: (box) => [
        _track('rotation', [
          _kf(0, 0),
          _kf(130, -5, 'easeInOut'),
          _kf(290, 5, 'easeInOut'),
          _kf(450, -2.4, 'easeInOut'),
          _kf(640, 0, 'easeInOut'),
        ]),
      ]),
  AnimationPreset('blink', 'Blink', PresetCategory.emphasis,
      durationMs: 480, glyph: PresetGlyph.blink, build: (box) => [
        _track('opacity', [
          _kf(0, 1),
          _kf(110, 0.25, 'linear'),
          _kf(240, 1, 'linear'),
          _kf(350, 0.25, 'linear'),
          _kf(480, 1, 'linear'),
        ]),
      ]),
  AnimationPreset('nudge', 'Nudge', PresetCategory.emphasis,
      durationMs: 320, glyph: PresetGlyph.nudge, build: (box) => [
        _track('x', [
          _kf(0, box[0]),
          _kf(120, box[0] + 15, 'easeOut'),
          _kf(320, box[0], 'snappy'),
        ]),
      ]),
];

AnimationTrack _track(String property, List<Keyframe> keyframes) =>
    AnimationTrack(property: property, keyframes: keyframes);

Keyframe _kf(double timeMs, double value, [String easing = 'easeOut']) =>
    Keyframe(timeMs: timeMs, value: value, easingId: easing);
