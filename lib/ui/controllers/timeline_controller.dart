import 'dart:math' as math;
import 'dart:ui' show Color;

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

  /// When on, edits made to an element while the bar is open and playback is
  /// parked write keyframes automatically (see [elementEdited]).
  bool autoKeyEnabled = true;

  String? selectedAnimId;
  String? selectedProperty;
  int? selectedKfIndex;

  /// Ids of every selected keyframe across the slide (multi-selection).
  /// The legacy [selectedProperty]/[selectedKfIndex] pair mirrors the most
  /// recently clicked frame for the single-frame inspector.
  final Set<String> selectedKfIds = {};

  /// Internal keyframe clipboard: property + local time + frame data.
  List<({String property, double timeMs, Keyframe kf})> _kfClipboard = [];
  bool get hasKfClipboard => _kfClipboard.isNotEmpty;
  int get kfSelectionCount => selectedKfIds.length;

  /// True when a single frame is addressable, which is what the curve editor
  /// needs to seed and apply an easing.
  bool get hasKeyframeSelection =>
      selectedAnimId != null &&
      selectedProperty != null &&
      selectedKfIndex != null;

  /// Easing id on the selected keyframe, for seeding the curve editor.
  String? get selectedKeyframeEasingId => selectedKeyframe?.easingId;

  /// The selected keyframe, or null when the selection is empty or stale.
  ///
  /// Resolved on read rather than cached: a keyframe can be deleted or
  /// reordered by an undo while the selection still points at its index.
  Keyframe? get selectedKeyframe {
    if (!hasKeyframeSelection) return null;
    final slide = slideOf();
    if (slide == null) return null;
    final animIndex =
        slide.animations.indexWhere((a) => a.id == selectedAnimId);
    if (animIndex == -1) return null;
    final track = trackOf(slide.animations[animIndex], selectedProperty!);
    if (track == null) return null;
    final index = selectedKfIndex!;
    if (index < 0 || index >= track.keyframes.length) return null;
    return track.keyframes[index];
  }

  /// Applies [easingId] to every selected keyframe.
  ///
  /// Operates on the whole multi-selection rather than only the most recent
  /// frame, because selecting several frames and setting one curve is the point
  /// of the multi-selection.
  void applyEasingToSelection(String easingId) {
    final slide = slideOf();
    if (slide == null) return;

    if (selectedKfIds.isEmpty) {
      if (!hasKeyframeSelection) return;
      setKeyframeEasing(
        selectedAnimId!,
        selectedProperty!,
        selectedKfIndex!,
        easingId,
      );
      return;
    }

    // Collected before mutating: patching a track rebuilds its keyframe list,
    // which would invalidate indices gathered lazily.
    final targets = <({String animId, String property, int index})>[];
    for (final animation in slide.animations) {
      for (final track in animation.tracks) {
        for (var index = 0; index < track.keyframes.length; index++) {
          if (selectedKfIds.contains(track.keyframes[index].id)) {
            targets.add((
              animId: animation.id,
              property: track.property,
              index: index,
            ));
          }
        }
      }
    }

    for (final target in targets) {
      setKeyframeEasing(
        target.animId,
        target.property,
        target.index,
        easingId,
      );
    }
  }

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

  void toggleAutoKey() {
    autoKeyEnabled = !autoKeyEnabled;
    notifyListeners();
  }

  void toggleVisible() => setVisible(!visible);

  /// Sets the timeline's visibility directly.
  ///
  /// The inspector's Animate tab drives this: opening the tab opens the
  /// timeline, and leaving it parks playback so the stage returns to rest.
  void setVisible(bool value) {
    if (visible == value) return;
    visible = value;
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
    selectedKfIds.clear();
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
        'x' => 'Position X',
        'y' => 'Position Y',
        'width' => 'Width',
        'height' => 'Height',
        'rotation' => 'Rotation',
        'opacity' => 'Opacity',
        'fillColor' => 'Fill color',
        'cornerRadius' => 'Corner radius',
        _ => p,
      };

  /// Stable per-property accent used across lanes, labels and the inspector
  /// so a property is recognizable by color at a glance (After Effects
  /// style).
  static Color? propertyColor(String p) => switch (p) {
        'x' || 'y' => const Color(0xFF64B5F6),
        'width' || 'height' => const Color(0xFFBA68C8),
        'rotation' => const Color(0xFFFFB74D),
        'opacity' => const Color(0xFFFFF176),
        'fillColor' => const Color(0xFFF48FB1),
        'cornerRadius' => const Color(0xFF4DB6AC),
        _ => null,
      };

  /// Creates a blank motion clip for [elementId] so keyframing can start
  /// from scratch — no preset required. Selects the existing clip instead
  /// when the element is already animated. Returns the clip id, or null
  /// when there is no slide to attach to.
  String? addClipFor(String elementId) {
    final slide = slideOf();
    if (slide == null) return null;
    final existing = slide.animations
        .where((a) => a.targetElementId == elementId)
        .firstOrNull;
    if (existing != null) {
      selectKeyframeless(existing.id);
      return existing.id;
    }
    final anim = ElementAnimation(
      id: 'anim-${DateTime.now().microsecondsSinceEpoch}',
      targetElementId: elementId,
    );
    mutate(() => slide.animations.add(anim),
        coalesceKey: 'add-clip:$elementId');
    selectKeyframeless(anim.id);
    return anim.id;
  }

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
        var tracks = anim.tracks;
        for (final t in anim.tracks) {
          tracks = upsertKeyframe(
            tracks,
            t.property,
            _captureKeyframeFor(anim.targetElementId, t.property, localMs),
          );
        }
        slide.animations[animIndex] = anim.copyWith(tracks: tracks);
      },
      coalesceKey: 'pose:$animId:${localMs.round()}',
    );
  }

  /// Auto-keyframe hook: the editor calls this after any mutation that
  /// changed an element's animatable values. While the keyframe bar is open
  /// and playback is parked, every changed property that already has a track
  /// gets a keyframe written at the playhead with the element's new value —
  /// scrub somewhere, move the object, and the motion follows.
  void elementEdited(String elementId, Set<String> properties) {
    if (!autoKeyEnabled || !visible || playing || scrubbing) return;
    if (properties.isEmpty) return;
    final slide = slideOf();
    if (slide == null) return;
    for (final row in rows()) {
      final anim = row.anim;
      if (anim.targetElementId != elementId) continue;
      final tracked =
          properties.where((p) => trackOf(anim, p) != null).toSet();
      if (tracked.isEmpty) continue;
      final absStart = (row.startMs + anim.delayMs).toDouble();
      // Outside its clip an edit belongs to the resting scene, not to the
      // motion; only writes under the playhead make sense.
      const eps = 0.5;
      if (playheadMs < absStart - eps ||
          playheadMs > absStart + anim.durationMs + eps) {
        continue;
      }
      final localMs = (playheadMs - absStart)
          .clamp(0.0, anim.durationMs.toDouble())
          .toDouble();

      mutate(
        () {
          final index = slide.animations.indexWhere((a) => a.id == anim.id);
          if (index == -1) return;
          var tracks = slide.animations[index].tracks;
          for (final p in tracked) {
            tracks = upsertKeyframe(
                tracks, p, _captureKeyframeFor(elementId, p, localMs));
          }
          slide.animations[index] =
              slide.animations[index].copyWith(tracks: tracks);
        },
        coalesceKey: 'auto-key:$elementId:${localMs.round()}',
      );
    }
  }

  /// Returns [tracks] with [kf] written on [property]: replaces the frame
  /// within 8ms of [kf.timeMs], otherwise inserts in time order.
  static List<AnimationTrack> upsertKeyframe(
      List<AnimationTrack> tracks, String property, Keyframe kf) {
    final trackIndex = tracks.indexWhere((t) => t.property == property);
    if (trackIndex == -1) {
      return [...tracks, AnimationTrack(property: property, keyframes: [kf])];
    }
    final kfs = [...tracks[trackIndex].keyframes];
    final existing = kfs.indexWhere((k) => (k.timeMs - kf.timeMs).abs() < 8);
    if (existing >= 0) {
      // The overwritten frame keeps its identity so selections and the
      // inspector stay anchored across rewrites.
      kfs[existing] = Keyframe(
        id: kfs[existing].id,
        timeMs: kf.timeMs,
        value: kf.value,
        colorHex: kf.colorHex,
        easingId: kf.easingId,
      );
    } else {
      kfs.add(kf);
      kfs.sort((a, b) => a.timeMs.compareTo(b.timeMs));
    }
    return [
      for (var i = 0; i < tracks.length; i++)
        i == trackIndex
            ? AnimationTrack(property: property, keyframes: kfs)
            : tracks[i],
    ];
  }

  /// Animatable properties whose values differ between two element states.
  /// Used by auto-keyframing to know which tracked properties to write.
  static Set<String> changedAnimatableProperties(
      Element? before, Element? after) {
    if (before == null || after == null) return const {};
    final changed = <String>{};
    void compare(double a, double b, String property) {
      if ((a - b).abs() > 1e-9) changed.add(property);
    }

    final ab = before.boundingBox;
    final bb = after.boundingBox;
    if (ab.length >= 4 && bb.length >= 4) {
      compare(ab[0], bb[0], 'x');
      compare(ab[1], bb[1], 'y');
      compare(ab[2], bb[2], 'width');
      compare(ab[3], bb[3], 'height');
    }
    compare(before.rotation, after.rotation, 'rotation');
    compare(before.opacity, after.opacity, 'opacity');
    compare(before.cornerRadius, after.cornerRadius, 'cornerRadius');
    if (before.fillColorHex != after.fillColorHex) changed.add('fillColor');
    return changed;
  }

  /// Upserts a keyframe at the playhead for EVERY animatable property,
  /// creating any missing tracks ("Key all" button). Running it again at
  /// another time simply writes the next column of frames.
  void keyAllProperties(String animId) {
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
        var tracks = anim.tracks;
        for (final p in [...numericProperties, ...colorProperties]) {
          tracks = upsertKeyframe(
              tracks, p, _captureKeyframeFor(anim.targetElementId, p, localMs));
        }
        slide.animations[animIndex] = anim.copyWith(tracks: tracks);
      },
      coalesceKey: 'key-all:$animId:${localMs.round()}',
    );
    selectKeyframeless(animId);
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
        final captured =
            _captureKeyframeFor(anim.targetElementId, property, localMs);
        slide.animations[animIndex] = anim.copyWith(
          tracks: upsertKeyframe(anim.tracks, property, captured),
        );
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

  // ---------------------------------------------------- multi keyframe ops

  /// Clicks a diamond.
  void selectSingleKf(String animId, String property, int kfIndex) {
    final slide = slideOf();
    selectedKfIds.clear();
    final anim =
        slide?.animations.where((a) => a.id == animId).firstOrNull;
    final track = anim == null ? null : trackOf(anim, property);
    if (track != null && kfIndex < track.keyframes.length) {
      selectedKfIds.add(track.keyframes[kfIndex].id);
    }
    selectKeyframe(animId, property, kfIndex);
  }

  void toggleKfInSelection(String animId, String property, int kfIndex) {
    final slide = slideOf();
    if (slide == null) return;
    final anim = slide.animations.where((a) => a.id == animId).firstOrNull;
    final track = anim == null ? null : trackOf(anim, property);
    if (track == null || kfIndex >= track.keyframes.length) return;
    final id = track.keyframes[kfIndex].id;
    selectedKfIds.contains(id)
        ? selectedKfIds.remove(id)
        : selectedKfIds.add(id);
    // The clicked frame stays the inspector's subject either way.
    selectKeyframe(animId, property, kfIndex);
    notifyListeners();
  }

  /// Selects every frame whose absolute clip time falls inside
  /// [[startMs], [endMs]] — the lane marquee band spans time across all
  /// clips, matching how motion editors treat a time range.
  void selectKfsInRange(double startMs, double endMs,
      {bool additive = false}) {
    if (!additive) selectedKfIds.clear();
    for (final row in rows()) {
      final absOffset = (row.startMs + row.anim.delayMs).toDouble();
      for (final track in row.anim.tracks) {
        for (final kf in track.keyframes) {
          final t = absOffset + kf.timeMs;
          if (t >= startMs - 1 && t <= endMs + 1) selectedKfIds.add(kf.id);
        }
      }
    }
    notifyListeners();
  }

  void selectAllKfsInClip(String animId) {
    selectedKfIds.clear();
    final anim =
        slideOf()?.animations.where((a) => a.id == animId).firstOrNull;
    if (anim == null) return;
    for (final track in anim.tracks) {
      selectedKfIds.addAll(track.keyframes.map((k) => k.id));
    }
    notifyListeners();
  }

  void clearKfSelection() {
    if (selectedKfIds.isEmpty) return;
    selectedKfIds.clear();
    notifyListeners();
  }

  /// Moves every selected frame by [deltaMs] (a per-clip local shift — all
  /// clips share the playhead scale). The shift clamps so no frame crosses
  /// an unselected neighbour or leaves its clip; relative order inside the
  /// selection is preserved.
  void moveSelectedKfs(double deltaMs) {
    if (selectedKfIds.isEmpty || deltaMs == 0) return;
    final slide = slideOf();
    if (slide == null) return;

    double feasible = deltaMs;
    for (final row in rows()) {
      for (final track in row.anim.tracks) {
        final sorted = [...track.keyframes]
          ..sort((a, b) => a.timeMs.compareTo(b.timeMs));
        for (var i = 0; i < sorted.length; i++) {
          final kf = sorted[i];
          if (!selectedKfIds.contains(kf.id)) continue;
          final prev = i > 0 && !selectedKfIds.contains(sorted[i - 1].id)
              ? sorted[i - 1].timeMs + 1.0
              : 0.0;
          final next = i < sorted.length - 1 &&
                  !selectedKfIds.contains(sorted[i + 1].id)
              ? sorted[i + 1].timeMs - 1.0
              : row.anim.durationMs.toDouble();
          if (deltaMs < 0) {
            final room = kf.timeMs - prev;
            if (room < -deltaMs) feasible = math.max(feasible, -room);
          } else {
            final room = next - kf.timeMs;
            if (room < deltaMs) feasible = math.min(feasible, room);
          }
        }
      }
    }

    mutate(
      () {
        for (var i = 0; i < slide.animations.length; i++) {
          final anim = slide.animations[i];
          var touched = false;
          final tracks = <AnimationTrack>[];
          for (final track in anim.tracks) {
            final hasSelected =
                track.keyframes.any((k) => selectedKfIds.contains(k.id));
            if (!hasSelected) {
              tracks.add(track);
              continue;
            }
            touched = true;
            tracks.add(AnimationTrack(
              property: track.property,
              keyframes: track.keyframes
                  .map((k) => selectedKfIds.contains(k.id)
                      ? k.copyWith(timeMs: k.timeMs + feasible)
                      : k)
                  .toList()
                ..sort((a, b) => a.timeMs.compareTo(b.timeMs)),
            ));
          }
          if (touched) {
            slide.animations[i] = anim.copyWith(tracks: tracks);
          }
        }
      },
      coalesceKey: 'kf-move-multi:${feasible.round()}',
    );
    notifyListeners();
  }

  /// Removes every selected frame; tracks that end up empty are dropped.
  void deleteSelectedKfs() {
    if (selectedKfIds.isEmpty) return;
    final slide = slideOf();
    if (slide == null) return;
    mutate(
      () {
        for (var i = 0; i < slide.animations.length; i++) {
          final anim = slide.animations[i];
          final tracks = <AnimationTrack>[];
          for (final track in anim.tracks) {
            final remaining =
                track.keyframes.where((k) => !selectedKfIds.contains(k.id));
            if (remaining.isEmpty) continue;
            tracks.add(AnimationTrack(
                property: track.property, keyframes: remaining.toList()));
          }
          slide.animations[i] = anim.copyWith(tracks: tracks);
        }
      },
      coalesceKey: null,
    );
    clearSelection();
  }

  /// Copies the selected frames into the internal clipboard. Times are kept
  /// as-is; paste re-anchors them under the playhead.
  bool copySelectedKfs() {
    if (selectedKfIds.isEmpty) return false;
    final copied = <({String property, double timeMs, Keyframe kf})>[];
    for (final row in rows()) {
      for (final track in row.anim.tracks) {
        for (final kf in track.keyframes) {
          if (selectedKfIds.contains(kf.id)) {
            copied.add((property: track.property, timeMs: kf.timeMs, kf: kf));
          }
        }
      }
    }
    if (copied.isEmpty) return false;
    _kfClipboard = copied;
    return true;
  }

  /// Pastes clipboard frames onto [targetAnimId] (defaults to the selected
  /// clip), anchored so the earliest copied frame lands at the playhead.
  /// Returns the number of frames written.
  int pasteKfs([String? targetAnimId]) {
    if (_kfClipboard.isEmpty) return 0;
    final slide = slideOf();
    if (slide == null) return 0;
    final animId = targetAnimId ?? selectedAnimId;
    if (animId == null) return 0;
    final animIndex =
        slide.animations.indexWhere((a) => a.id == animId);
    if (animIndex == -1) return 0;
    final anim = slide.animations[animIndex];
    final anchorLocal = (playheadMs - scheduledStartOf(anim) - anim.delayMs)
        .clamp(0, anim.durationMs.toDouble())
        .toDouble();
    final earliest =
        _kfClipboard.map((c) => c.timeMs).reduce(math.min);
    final offset = anchorLocal - earliest;

    mutate(
      () {
        final written = <String>{};
        var tracks = slide.animations[animIndex].tracks;
        for (final item in _kfClipboard) {
          final t = (item.timeMs + offset)
              .clamp(0.0, anim.durationMs.toDouble())
              .toDouble();
          // Fresh identity per pasted clone; when a clone lands on an
          // existing frame the existing frame wins and its id joins the
          // new selection instead.
          final clone = Keyframe(
            timeMs: t,
            value: item.kf.value,
            colorHex: item.kf.colorHex,
            easingId: item.kf.easingId,
          );
          final track = tracks
              .where((tr) => tr.property == item.property)
              .firstOrNull;
          final replaced = track?.keyframes
              .where((k) => (k.timeMs - t).abs() < 8)
              .firstOrNull;
          written.add(replaced?.id ?? clone.id);
          tracks = upsertKeyframe(tracks, item.property, replaced ?? clone);
        }
        slide.animations[animIndex] =
            slide.animations[animIndex].copyWith(tracks: tracks);
        selectedKfIds
          ..clear()
          ..addAll(written);
      },
      coalesceKey: 'kf-paste:$animId:${anchorLocal.round()}',
    );
    selectKeyframeless(animId);
    return _kfClipboard.length;
  }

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
