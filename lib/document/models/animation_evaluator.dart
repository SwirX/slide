import 'dart:ui';

import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/document/models/keyframe.dart';

/// Evaluates animation tracks at a point in time.
///
/// Keyframes are sorted by time; between two frames the segment easing of the
/// LATER frame drives progress. Numeric values interpolate directly, colors
/// lerp in RGB space via their hex strings.
int a8(double component01) =>
    (component01 * 255.0).round().clamp(0, 255);

class AnimationEvaluator {
  static AnimationTrack sorted(AnimationTrack track) => AnimationTrack(
        property: track.property,
        keyframes: [...track.keyframes]..sort((a, b) => a.timeMs.compareTo(b.timeMs)),
      );

  /// Returns null when [timeMs] sits before the first or after the last
  /// frame, letting callers decide hold-before / hold-after semantics.
  static double? numberAt(AnimationTrack rawTrack, double timeMs,
      {List<CurveDef> extraCurves = const []}) {
    if (rawTrack.keyframes.isEmpty) return null;
    final track = sorted(rawTrack);
    final first = track.keyframes.first;
    final last = track.keyframes.last;
    if (timeMs <= first.timeMs) return first.value;
    if (timeMs >= last.timeMs) return last.value;

    for (var i = 1; i < track.keyframes.length; i++) {
      final to = track.keyframes[i];
      final from = track.keyframes[i - 1];
      if (timeMs <= to.timeMs) {
        final span = to.timeMs - from.timeMs;
        final local = span <= 0 ? 1.0 : (timeMs - from.timeMs) / span;
        final eased =
            findCurve(to.easingId, extra: extraCurves)?.cubic.transform(local) ??
                local;
        return from.value + (to.value - from.value) * eased;
      }
    }
    return last.value;
  }

  static String? colorAt(AnimationTrack rawTrack, double timeMs,
      {List<CurveDef> extraCurves = const []}) {
    if (rawTrack.keyframes.isEmpty) return null;
    final track = sorted(rawTrack);
    Color parse(String hex) {
      var h = hex.replaceFirst('#', '');
      if (h.length == 6) h = 'FF$h';
      final v = int.parse(h, radix: 16);
      return Color.fromARGB(
        (v >> 24) & 0xFF,
        (v >> 16) & 0xFF,
        (v >> 8) & 0xFF,
        v & 0xFF,
      );
    }

    Color mix(Color a, Color b, double t) => Color.fromARGB(
          lerpDouble((a.a * 255.0).round(), (b.a * 255.0).round(), t)!
              .round()
              .clamp(0, 255),
          lerpDouble((a.r * 255.0).round(), (b.r * 255.0).round(), t)!
              .round()
              .clamp(0, 255),
          lerpDouble((a.g * 255.0).round(), (b.g * 255.0).round(), t)!
              .round()
              .clamp(0, 255),
          lerpDouble((a.b * 255.0).round(), (b.b * 255.0).round(), t)!
              .round()
              .clamp(0, 255),
        );

    String encode(Color c) {
      final argb = ((a8(c.a) << 24) |
              (a8(c.r) << 16) |
              (a8(c.g) << 8) |
              a8(c.b)) &
          0xFFFFFFFF;
      return '#${argb.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
    }

    final first = track.keyframes.first;
    final last = track.keyframes.last;
    if (timeMs <= first.timeMs) return first.colorHex ?? first.value.toString();
    if (timeMs >= last.timeMs) return last.colorHex ?? last.value.toString();

    for (var i = 1; i < track.keyframes.length; i++) {
      final to = track.keyframes[i];
      final from = track.keyframes[i - 1];
      if (timeMs <= to.timeMs) {
        final a = from.colorHex != null
            ? parse(from.colorHex!)
            : Color(from.value.toInt());
        final b =
            to.colorHex != null ? parse(to.colorHex!) : Color(to.value.toInt());
        final span = to.timeMs - from.timeMs;
        final local = span <= 0 ? 1.0 : (timeMs - from.timeMs) / span;
        final eased =
            findCurve(to.easingId, extra: extraCurves)?.cubic.transform(local) ??
                local;
        return encode(mix(a, b, eased));
      }
    }
    return last.colorHex ?? last.value.toString();
  }
}
