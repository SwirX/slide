/// How an animation starts playing.
import 'package:slide/document/models/keyframe.dart';

enum AnimationTrigger {
  onSlideStart,
  withPrevious,
  afterPrevious,
  onClick;

  String get label => switch (this) {
        onSlideStart => 'On slide start',
        withPrevious => 'With previous',
        afterPrevious => 'After previous',
        onClick => 'On click',
      };
}

/// An animation applied to one element of a slide: a set of property tracks
/// played over [durationMs], started according to [trigger].
class ElementAnimation {
  final String id;
  final String targetElementId;
  final AnimationTrigger trigger;
  final int delayMs;
  final int durationMs;
  final List<AnimationTrack> tracks;

  const ElementAnimation({
    required this.id,
    required this.targetElementId,
    this.trigger = AnimationTrigger.onSlideStart,
    this.delayMs = 0,
    this.durationMs = 600,
    this.tracks = const [],
  });

  ElementAnimation copyWith({
    String? id,
    String? targetElementId,
    AnimationTrigger? trigger,
    int? delayMs,
    int? durationMs,
    List<AnimationTrack>? tracks,
  }) =>
      ElementAnimation(
        id: id ?? this.id,
        targetElementId: targetElementId ?? this.targetElementId,
        trigger: trigger ?? this.trigger,
        delayMs: delayMs ?? this.delayMs,
        durationMs: durationMs ?? this.durationMs,
        tracks: tracks ?? this.tracks,
      });

  Map<String, dynamic> toJson() => {
        'id': id,
        'targetElementId': targetElementId,
        'trigger': trigger.name,
        'delayMs': delayMs,
        'durationMs': durationMs,
        'tracks': tracks.map((t) => t.toJson()).toList(),
      };

  factory ElementAnimation.fromJson(Map<String, dynamic> json) =>
      ElementAnimation(
        id: json['id'] as String? ?? '',
        targetElementId: json['targetElementId'] as String? ?? '',
        trigger: AnimationTrigger.values.firstWhere(
          (t) => t.name == json['trigger'],
          orElse: () => AnimationTrigger.onSlideStart,
        ),
        delayMs: (json['delayMs'] as num?)?.toInt() ?? 0,
        durationMs: (json['durationMs'] as num?)?.toInt() ?? 600,
        tracks: ((json['tracks'] as List?) ?? [])
            .map((t) => AnimationTrack.fromJson(Map<String, dynamic>.from(t)))
            .toList(),
      );
}
