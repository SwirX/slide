import 'package:slide/document/models/animation_evaluator.dart';
import 'package:slide/document/models/element_animation.dart';

/// Resolved render overrides for one element at a moment in time.
class ElementAnimState {
  double? x, y, width, height;
  double? opacity;
  double? rotation;
  String? fillColorHex;

  bool get isEmpty =>
      x == null &&
      y == null &&
      width == null &&
      height == null &&
      opacity == null &&
      rotation == null &&
      fillColorHex == null;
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
    var total = 0;
    final result = <ScheduledAnimation>[];
    for (final anim in animations) {
      final isClick = anim.trigger == AnimationTrigger.onClick;
      if (isClick && !includeOnClick) continue;
      final int start;
      switch (anim.trigger) {
        case AnimationTrigger.onSlideStart:
          start = 0;
        case AnimationTrigger.withPrevious:
          start = lastStart;
        case AnimationTrigger.afterPrevious:
        case AnimationTrigger.onClick:
          start = lastEnd;
      }
      final end = start + anim.delayMs + anim.durationMs;
      result.add(ScheduledAnimation(anim, start));
      if (!isClick) {
        lastStart = start;
        lastEnd = end;
        if (end > total) total = end;
      } else {
        // Click animations still reserve the tail for total length purposes.
        if (end > total) total = end;
      }
    }
    return SlideTimeline(result, total);
  }

  /// Animations whose click trigger belongs to [elementId].
  List<ElementAnimation> clickAnimationsFor(String elementId) => scheduled
      .map((s) => s.animation)
      .where((a) =>
          a.trigger == AnimationTrigger.onClick && a.targetElementId == elementId)
      .toList();

  /// Aggregated overrides across every scheduled animation at [elapsedMs].
  /// Later-starting animations win conflicts so entrances can chain.
  Map<String, ElementAnimState> statesAt(double elapsedMs,
      ) {
    final out = <String, ElementAnimState>{};
    for (final s in scheduled) {
      final local = elapsedMs - s.startMs - s.animation.delayMs;
      if (local <= 0 && elapsedMs >= s.startMs) {
        // Delay window: hold pre-values (first keyframes).
      }
      if (local < 0 || local > s.animation.durationMs) continue;
      for (final track in s.animation.tracks) {
        final state = out.putIfAbsent(
            s.animation.targetElementId, () => ElementAnimState());
        switch (track.property) {
          case 'x':
            state.x =
                AnimationEvaluator.numberAt(track, local, extraCurves: []);
          case 'y':
            state.y =
                AnimationEvaluator.numberAt(track, local, extraCurves: []);
          case 'width':
            state.width =
                AnimationEvaluator.numberAt(track, local, extraCurves: []);
          case 'height':
            state.height =
                AnimationEvaluator.numberAt(track, local, extraCurves: []);
          case 'rotation':
            state.rotation =
                AnimationEvaluator.numberAt(track, local, extraCurves: []);
          case 'opacity':
            state.opacity =
                AnimationEvaluator.numberAt(track, local, extraCurves: []);
          case 'fillColor':
            state.fillColorHex = AnimationEvaluator.colorAt(track, local);
        }
      }
    }
    out.removeWhere((_, st) => st.isEmpty);
    return out;
  }
}
