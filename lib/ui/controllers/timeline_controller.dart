import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/keyframe.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/slide_timeline.dart';

/// One scheduled clip row in the timeline. [startMs] is the schedule anchor
/// BEFORE the clip's own delay; [absStartMs] is where the bar actually sits.
class ClipRow {
  final ElementAnimation anim;
  final int startMs;

  const ClipRow(this.anim, this.startMs);

  int get absStartMs => startMs + anim.delayMs;
  int get endMs => absStartMs + anim.durationMs;
}

/// Editing brain behind the bottom timeline bar.
///
/// The controller never owns document data: it reads the live [Slide] through
/// [slideOf] and funnels every change through [mutate] so the host page can
/// keep undo history and preview invalidation in one place.
class TimelineController extends ChangeNotifier {
  final Slide? Function() slideOf;
  final void Function(VoidCallback mutation, {String? coalesceKey}) mutate;

  /// Live element lookup so newly added keyframes can capture real values.
  final Element? Function(String elementId) elementOf;

  double playheadMs = 0;
  bool playing = false;

  /// True while the user is dragging the ruler or a diamond; the canvas
  /// previews the pose under the playhead during scrubs, then snaps back.
  bool scrubbing = false;
  double pxPerMs = 0.14;
  bool visible = false;

  String? selectedAnimId;
  String? selectedProperty;
  int? selectedKfIndex;

  TimelineController({
    required this.slideOf,
    required this.mutate,
    required this.elementOf,
  });

  // ------------------------------------------------------------- schedule

  /// Scheduled clips for the current slide, ordered by start time.
  List<ClipRow> rows() {
    final slide = slideOf();
    if (slide == null) return const [];
    final tl = SlideTimeline.build(slide.animations);
    final list = [
      for (final s in tl.scheduled)
        if (s.animation.tracks.isNotEmpty ||
            s.animation.trigger != AnimationTrigger.onClick)
          ClipRow(s.animation, s.startMs),
    ]..sort((a, b) {
        final c = a.startMs.compareTo(b.startMs);
        if (c != 0) return c;
        return a.anim.id.compareTo(b.anim.id);
      });
    return list;
  }

  int scheduledStartOf(ElementAnimation anim) {
    for (final r in rows()) {
      if (r.anim.id == anim.id) return r.startMs;
    }
    return 0;
  }

  int get totalMs {
    var total = 2000;
    for (final r in rows()) {
      final end = r.startMs + r.anim.delayMs + r.anim.durationMs;
      if (end > total) total = end;
    }
    return total;
  }

  // ------------------------------------------------------------- playback

  void tick(double deltaMs) {
    if (!playing) return;
    final next = playheadMs + deltaMs;
    if (next >= totalMs) {
      playheadMs = 0;
    } else {
      playheadMs = next;
    }
    notifyListeners();
  }

  void seek(double ms) {
    playheadMs = ms.clamp(0, totalMs.toDouble());
    notifyListeners();
  }

  void beginScrub() {
    scrubbing = true;
    notifyListeners();
  }

  void endScrub() {
    scrubbing = false;
    notifyListeners();
  }

  void setPlaying(bool value) {
    playing = value;
    notifyListeners();
  }

  void togglePlay() => setPlaying(!playing);

  void toggleVisible() {
    visible = !visible;
    if (!visible) {
      playing = false;
      playheadMs = 0;
    }
    notifyListeners();
  }

  void setZoom(double v) {
    pxPerMs = v.clamp(0.04, 2.4);
    notifyListeners();
  }

  // -------------------------------------------------------------- selection

  void selectKeyframe(String animId, String property, int kfIndex) {
    selectedAnimId = animId;
    selectedProperty = property;
    selectedKfIndex = kfIndex;
    notifyListeners();
  }

  /// Highlights a clip without pinning any particular keyframe row.
  void selectKeyframeless(String animId) {
    selectedAnimId = animId;
    selectedProperty = null;
    selectedKfIndex = null;
    notifyListeners();
  }

  void clearSelection() {
    selectedAnimId = null;
    selectedProperty = null;
    selectedKfIndex = null;
    notifyListeners();
  }

  // -------------------------------------------------------------- keyframes

  AnimationTrack? trackOf(ElementAnimation anim, String property) =>
      anim.tracks.where((t) => t.property == property).firstOrNull;

  /// Current base value of an animatable property straight off the element.
  static double? baseNumberValue(Element? e, String property) {
    if (e == null) return null;
    switch (property) {
      case 'x':
        return e.boundingBox[0];
      case 'y':
        return e.boundingBox[1];
      case 'width':
        return e.boundingBox[2];
      case 'height':
        return e.boundingBox[3];
      case 'rotation':
        return e.rotation;
      case 'opacity':
        return e.opacity;
      case 'cornerRadius':
        return e.cornerRadius;
      default:
        return null;
    }
  }

  static const List<String> numericProperties = [
    'x',
    'y',
    'width',
    'height',
    'rotation',
    'opacity',
    'cornerRadius',
  ];

  static const List<String> colorProperties = ['fillColor'];

  static String propertyLabel(String p) => switch (p) {
        'x' => 'X',
        'y' => 'Y',
        'width' => 'W',
        'height' => 'H',
        'rotation' => 'Rotation',
        'opacity' => 'Opacity',
        'fillColor' => 'Fill',
        'cornerRadius' => 'Radius',
        _ => p,
      };

  /// Adds a brand-new track to an animation and seeds it with one keyframe
  /// capturing the element's live value at the playhead.
  void addTrack(String animId, String property) {
    final slide = slideOf();
    if (slide == null) return;
    final animIndex =
        slide.animations.indexWhere((a) => a.id == animId);
    if (animIndex == -1) return;
    final anim = slide.animations[animIndex];
    if (trackOf(anim, property) != null) return;
    final localMs = (playheadMs - scheduledStartOf(anim) - anim.delayMs)
        .clamp(0, anim.durationMs.toDouble());

    mutate(
      () {
        final kf =
            _captureKeyframeFor(anim.targetElementId, property, localMs.toDouble());
        final updated = anim.copyWith(tracks: [
          ...anim.tracks,
          AnimationTrack(property: property, keyframes: [kf]),
        ]);
        slide.animations[animIndex] = updated;
      },
      coalesceKey: 'add-track:$animId:$property',
    );
    selectKeyframe(animId, property, 0);
  }

  /// Upserts a keyframe at the playhead for every track of the animation,
  /// capturing the element's current pose ("Capture pose" button).
  void capturePose(String animId) {
    final slide = slideOf();
    if (slide == null) return;
    final animIndex = slide.animations.indexWhere((a) => a.id == animId);
    if (animIndex == -1) return;
    final anim = slide.animations[animIndex];
    final localMs = (playheadMs - scheduledStartOf(anim) - anim.delayMs)
        .clamp(0, anim.durationMs.toDouble())
        .toDouble();

    mutate(
      () {
        final tracks = <AnimationTrack>[];
        for (final t in anim.tracks) {
          final kfs = [...t.keyframes];
          final existing =
              kfs.indexWhere((k) => (k.timeMs - localMs).abs() < 8);
          final captured =
              _captureKeyframeFor(anim.targetElementId, t.property, localMs);
          if (existing >= 0) {
            kfs[existing] = captured;
          } else {
            kfs.add(captured);
            kfs.sort((a, b) => a.timeMs.compareTo(b.timeMs));
          }
          tracks.add(AnimationTrack(property: t.property, keyframes: kfs));
        }
        slide.animations[animIndex] = anim.copyWith(tracks: tracks);
      },
      coalesceKey: 'pose:$animId:${localMs.round()}',
    );
  }

  /// Adds/updates one keyframe on [property] at [globalMs] with the element's
  /// current value (double-click on a lane).
  void addKeyframeAt(String animId, String property, double globalMs) {
    final slide = slideOf();
    if (slide == null) return;
    final animIndex = slide.animations.indexWhere((a) => a.id == animId);
    if (animIndex == -1) return;
    final anim = slide.animations[animIndex];
    final localMs =
        (globalMs - scheduledStartOf(anim) - anim.delayMs)
            .clamp(0, anim.durationMs.toDouble())
            .toDouble();

    mutate(
      () {
        final track = trackOf(anim, property);
        final captured = _captureKeyframeFor(anim.targetElementId, property, localMs);
        if (track == null) {
          slide.animations[animIndex] = anim.copyWith(tracks: [
            ...anim.tracks,
            AnimationTrack(property: property, keyframes: [captured]),
          ]);
        } else {
          final kfs = [...track.keyframes];
          final existing =
              kfs.indexWhere((k) => (k.timeMs - localMs).abs() < 8);
          if (existing >= 0) {
            kfs[existing] = captured;
          } else {
            kfs.add(captured);
            kfs.sort((a, b) => a.timeMs.compareTo(b.timeMs));
          }
          final tracks = anim.tracks
              .map((t) => t.property == property
                  ? AnimationTrack(property: property, keyframes: kfs)
                  : t)
              .toList();
          slide.animations[animIndex] = anim.copyWith(tracks: tracks);
        }
      },
      coalesceKey: null,
    );

    final refreshed = slide.animations[animIndex];
    final track = trackOf(refreshed, property);
    final idx = track == null
        ? 0
        : track.keyframes
            .indexWhere((k) => (k.timeMs - localMs).abs() < 8);
    selectKeyframe(animId, property, idx < 0 ? 0 : idx);
  }

  Keyframe _captureKeyframeFor(
      String elementId, String property, double localMs) {
    final element = elementOf(elementId);
    return Keyframe(
      timeMs: localMs,
      value: baseNumberValue(element, property) ??
          (property == 'opacity' ? 1 : 0),
      colorHex: property == 'fillColor' ? element?.fillColorHex : null,
      easingId: 'easeInOut',
    );
  }

  /// Moves a keyframe along time, keeping order and staying inside the clip.
  void moveKeyframe(
      String animId, String property, int kfIndex, double globalMs) {
    final slide = slideOf();
    if (slide == null) return;
    final animIndex = slide.animations.indexWhere((a) => a.id == animId);
    if (animIndex == -1) return;
    final anim = slide.animations[animIndex];
    final track = trackOf(anim, property);
    if (track == null || kfIndex >= track.keyframes.length) return;
    final localMs =
        (globalMs - scheduledStartOf(anim) - anim.delayMs)
            .clamp(0, anim.durationMs.toDouble());

    final sorted = AnimationEvaluatorSorted.of(track);
    final count = sorted.length;
    final prev = kfIndex > 0 ? sorted[kfIndex - 1].timeMs : 0.0;
    final next = kfIndex < count - 1
        ? sorted[kfIndex + 1].timeMs
        : math.max(anim.durationMs.toDouble(), 1);

    // Frames must stay a hair apart: two diamonds sharing one timestamp
    // stack perfectly on screen and the buried one can never be grabbed
    // again. When both neighbours already touch there is no free slot, so
    // the frame parks on top of them (still visible thanks to the lane's
    // tie-offset rendering).
    const eps = 1.0;
    final double lo;
    final double hi;
    if (count == 1) {
      lo = 0;
      hi = math.max(anim.durationMs.toDouble(), 1);
    } else if (kfIndex == 0) {
      lo = 0;
      hi = next - eps;
    } else if (kfIndex == count - 1) {
      lo = prev + eps;
      hi = math.max(anim.durationMs.toDouble(), 1);
    } else {
      lo = prev + eps;
      hi = next - eps;
    }
    final double clamped;
    if (hi < lo) {
      clamped = localMs < prev
          ? prev.toDouble()
          : localMs > next
              ? next.toDouble()
              : (prev + next) / 2;
    } else {
      clamped = localMs.clamp(lo, hi).toDouble();
    }

    // Find the original index in the unsorted list (identity by time+value).
    final target = sorted[kfIndex];
    final originalIndex = track.keyframes.indexOf(target);

    mutate(
      () {
        final kfs = [...track.keyframes];
        if (originalIndex >= 0 && originalIndex < kfs.length) {
          kfs[originalIndex] = kfs[originalIndex].copyWith(timeMs: clamped);
          kfs.sort((a, b) => a.timeMs.compareTo(b.timeMs));
        }
        final tracks = anim.tracks
            .map((t) => t.property == property
                ? AnimationTrack(property: property, keyframes: kfs)
                : t)
            .toList();
        slide.animations[animIndex] = anim.copyWith(tracks: tracks);
      },
      coalesceKey: 'kf-move:$animId:$property',
    );
  }

  void deleteKeyframe(String animId, String property, int kfIndex) {
    final slide = slideOf();
    if (slide == null) return;
    final animIndex = slide.animations.indexWhere((a) => a.id == animId);
    if (animIndex == -1) return;
    final anim = slide.animations[animIndex];
    final track = trackOf(anim, property);
    if (track == null || kfIndex >= track.keyframes.length) return;

    mutate(
      () {
        final kfs = [...track.keyframes]..removeAt(kfIndex);
        final tracks = kfs.isEmpty
            ? anim.tracks.where((t) => t.property != property).toList()
            : anim.tracks
                .map((t) => t.property == property
                    ? AnimationTrack(property: property, keyframes: kfs)
                    : t)
                .toList();
        slide.animations[animIndex] = anim.copyWith(tracks: tracks);
      },
      coalesceKey: null,
    );
    clearSelection();
  }

  void setKeyframeNumber(
      String animId, String property, int kfIndex, double value) {
    _patchKeyframe(animId, property, kfIndex,
        (k) => k.copyWith(value: value, colorHex: null));
  }

  void setKeyframeColor(
      String animId, String property, int kfIndex, String hex) {
    _patchKeyframe(animId, property, kfIndex, (k) => k.copyWith(colorHex: hex));
  }

  void setKeyframeEasing(
      String animId, String property, int kfIndex, String easingId) {
    _patchKeyframe(
        animId, property, kfIndex, (k) => k.copyWith(easingId: easingId));
  }

  void setKeyframeTime(
      String animId, String property, int kfIndex, double localMs) {
    _patchKeyframe(
        animId, property, kfIndex, (k) => k.copyWith(timeMs: localMs));
  }

  void _patchKeyframe(String animId, String property, int kfIndex,
      Keyframe Function(Keyframe) change) {
    final slide = slideOf();
    if (slide == null) return;
    final animIndex = slide.animations.indexWhere((a) => a.id == animId);
    if (animIndex == -1) return;
    final anim = slide.animations[animIndex];
    final track = trackOf(anim, property);
    if (track == null || kfIndex >= track.keyframes.length) return;

    mutate(
      () {
        final kfs = [...track.keyframes];
        kfs[kfIndex] = change(kfs[kfIndex]);
        kfs.sort((a, b) => a.timeMs.compareTo(b.timeMs));
        final tracks = anim.tracks
            .map((t) => t.property == property
                ? AnimationTrack(property: property, keyframes: kfs)
                : t)
            .toList();
        slide.animations[animIndex] = anim.copyWith(tracks: tracks);
      },
      coalesceKey: 'kf-patch:$animId:$property:$kfIndex',
    );
  }

  // ------------------------------------------------------------------ clips

  /// Dragging a clip re-bases it to an absolute position: its trigger becomes
  /// "on slide start" with the delay carrying the whole offset.
  void moveClip(String animId, double newStartGlobalMs) {
    final slide = slideOf();
    if (slide == null) return;
    final animIndex = slide.animations.indexWhere((a) => a.id == animId);
    if (animIndex == -1) return;
    final anim = slide.animations[animIndex];

    mutate(
      () {
        slide.animations[animIndex] = anim.copyWith(
          trigger: AnimationTrigger.onSlideStart,
          delayMs: newStartGlobalMs.round().clamp(0, 60000),
        );
      },
      coalesceKey: 'clip-move:$animId',
    );
  }

  /// Right-edge resize; refuses to shrink past the last keyframe.
  void resizeClip(String animId, double newDurationMs) {
    final slide = slideOf();
    if (slide == null) return;
    final animIndex = slide.animations.indexWhere((a) => a.id == animId);
    if (animIndex == -1) return;
    final anim = slide.animations[animIndex];
    var last = 100.0;
    for (final t in anim.tracks) {
      for (final k in t.keyframes) {
        if (k.timeMs > last) last = k.timeMs;
      }
    }
    final duration =
        newDurationMs.round().clamp(last.ceil() + 20, 60000).toInt();

    mutate(
      () {
        slide.animations[animIndex] = anim.copyWith(durationMs: duration);
      },
      coalesceKey: 'clip-resize:$animId',
    );
  }

  /// Removes every animation targeting [elementId]; used when elements die.
  void removeAnimationsFor(String elementId) {
    final slide = slideOf();
    if (slide == null) return;
    mutate(
      () => slide.animations.removeWhere((a) => a.targetElementId == elementId),
      coalesceKey: null,
    );
    clearSelection();
  }
}

/// Tiny helper mirroring AnimationEvaluator.sorted without importing ui.
class AnimationEvaluatorSorted {
  static List<Keyframe> of(AnimationTrack track) =>
      [...track.keyframes]..sort((a, b) => a.timeMs.compareTo(b.timeMs));
}
