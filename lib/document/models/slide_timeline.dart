import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/document/models/animation_evaluator.dart';
import 'package:slide/document/models/element_animation.dart';

/// Resolved render overrides for one element at a moment in time.
///
/// Every animatable property in [TimelineController.numericProperties] plus
/// [TimelineController.colorProperties] must have a field here. A property that
/// can be keyframed but has no field is recorded by the timeline and then
/// silently dropped at render time, which is what happened to `cornerRadius`.
class ElementAnimState {
  double? x, y, width, height;
  double? opacity;
  double? rotation;
  double? cornerRadius;
  String? fillColorHex;

  bool get isEmpty =>
      x == null &&
      y == null &&
      width == null &&
      height == null &&
      opacity == null &&
      rotation == null &&
      cornerRadius == null &&
      fillColorHex == null;

  /// True when the override changes the element's box, so the canvas knows
  /// whether selection handles need repositioning.
  bool get affectsGeometry =>
      x != null || y != null || width != null || height != null;
}

/// One scheduled playthrough: an animation plus its computed start time.
class ScheduledAnimation {
  final ElementAnimation animation;
  final int startMs;

  const ScheduledAnimation(this.animation, this.startMs);
}

/// Builds the playback order for a slide's animations according to their
/// triggers and evaluates them into [ElementAnimState]s.
class SlideTimeline {
  final List<ScheduledAnimation> scheduled;
  final int totalMs;

  const SlideTimeline(this.scheduled, this.totalMs);

  factory SlideTimeline.build(List<ElementAnimation> animations,
      {bool includeOnClick = true}) {
    var lastStart = 0;
    var lastEnd = 0;
    final out = <ScheduledAnimation>[];

    for (final animation in animations) {
      if (!includeOnClick && animation.trigger == AnimationTrigger.onClick) {
        continue;
      }
      final start = switch (animation.trigger) {
        AnimationTrigger.onSlideStart => 0,
        AnimationTrigger.withPrevious => lastStart,
        AnimationTrigger.afterPrevious => lastEnd,
        AnimationTrigger.onClick => lastEnd,
      };
      out.add(ScheduledAnimation(animation, start));
      lastStart = start;
      lastEnd = start + animation.delayMs + animation.durationMs;
    }

    var total = 0;
    for (final entry in out) {
      final end =
          entry.startMs + entry.animation.delayMs + entry.animation.durationMs;
      if (end > total) total = end;
    }
    return SlideTimeline(out, total);
  }

  /// Click-triggered animations targeting [elementId], for the presenter's
  /// tap-to-advance handling.
  List<ElementAnimation> clickAnimationsFor(String elementId) => scheduled
      .map((entry) => entry.animation)
      .where((animation) =>
          animation.trigger == AnimationTrigger.onClick &&
          animation.targetElementId == elementId)
      .toList();

  /// Evaluates every scheduled animation at [elapsedMs].
  ///
  /// [extraCurves] carries the deck's own curves. It used to be hardcoded to an
  /// empty list here, so a keyframe referencing a deck curve fell back to linear
  /// during playback while looking correct in the curve editor.
  Map<String, ElementAnimState> statesAt(
    double elapsedMs, {
    List<CurveDef> extraCurves = const [],
  }) {
    final out = <String, ElementAnimState>{};

    for (final entry in scheduled) {
      final local = elapsedMs - entry.startMs - entry.animation.delayMs;

      // Before the clip opens or after it closes there is nothing to compose.
      // Values outside the window are the element's own, not a held pose.
      if (local < 0 || local > entry.animation.durationMs) continue;

      for (final track in entry.animation.tracks) {
        final state = out.putIfAbsent(
          entry.animation.targetElementId,
          ElementAnimState.new,
        );

        switch (track.property) {
          case 'x':
            state.x = AnimationEvaluator.numberAt(
              track,
              local,
              extraCurves: extraCurves,
            );
          case 'y':
            state.y = AnimationEvaluator.numberAt(
              track,
              local,
              extraCurves: extraCurves,
            );
          case 'width':
            state.width = AnimationEvaluator.numberAt(
              track,
              local,
              extraCurves: extraCurves,
            );
          case 'height':
            state.height = AnimationEvaluator.numberAt(
              track,
              local,
              extraCurves: extraCurves,
            );
          case 'rotation':
            state.rotation = AnimationEvaluator.numberAt(
              track,
              local,
              extraCurves: extraCurves,
            );
          case 'opacity':
            state.opacity = AnimationEvaluator.numberAt(
              track,
              local,
              extraCurves: extraCurves,
            );
          case 'cornerRadius':
            state.cornerRadius = AnimationEvaluator.numberAt(
              track,
              local,
              extraCurves: extraCurves,
            );
          case 'fillColor':
            state.fillColorHex = AnimationEvaluator.colorAt(
              track,
              local,
              extraCurves: extraCurves,
            );
        }
      }
    }

    out.removeWhere((_, state) => state.isEmpty);
    return out;
  }
}
