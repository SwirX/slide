/// A single keyframe on an animation track.
///
/// [id] gives every frame a stable identity across edits, undo snapshots and
/// clipboard round-trips — multi-selection and move operations address frames
/// by id, not list index. [timeMs] positions the frame inside its parent
/// animation timeline. Numeric properties store [value]; color properties
/// store [colorHex] so a track can carry either without generics leaking
/// into persistence.
class Keyframe {
  final String id;
  final double timeMs;
  final double value;
  final String? colorHex;

  /// Easing applied between the previous keyframe and this one; references
  /// a built-in preset id or a deck-defined custom curve id.
  final String easingId;

  static int _sequence = 0;

  Keyframe({
    String? id,
    required this.timeMs,
    required this.value,
    this.colorHex,
    this.easingId = 'linear',
  }) : id = id ??
            'kf-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-'
                '${(_sequence++).toRadixString(36)}';

  /// Identity survives every edit; only explicit [newId] re-keys a frame
  /// (used when pasting clones).
  Keyframe copyWith({
    double? timeMs,
    double? value,
    String? colorHex,
    String? easingId,
    String? newId,
  }) =>
      Keyframe(
        id: newId ?? id,
        timeMs: timeMs ?? this.timeMs,
        value: value ?? this.value,
        colorHex: colorHex ?? this.colorHex,
        easingId: easingId ?? this.easingId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'timeMs': timeMs,
        'value': value,
        if (colorHex != null) 'colorHex': colorHex,
        'easingId': easingId,
      };

  factory Keyframe.fromJson(Map<String, dynamic> json) => Keyframe(
        id: json['id'] as String?,
        timeMs: (json['timeMs'] as num?)?.toDouble() ?? 0,
        value: (json['value'] as num?)?.toDouble() ?? 0,
        colorHex: json['colorHex'] as String?,
        easingId: json['easingId'] as String? ?? 'linear',
      );
}

/// One animated property of an element: an ordered list of keyframes plus a
/// stable property path such as `x`, `width`, `rotation`, `fillColor`.
class AnimationTrack {
  final String property;
  final List<Keyframe> keyframes;

  const AnimationTrack({required this.property, required this.keyframes});

  Map<String, dynamic> toJson() => {
        'property': property,
        'keyframes': keyframes.map((k) => k.toJson()).toList(),
      };

  factory AnimationTrack.fromJson(Map<String, dynamic> json) =>
      AnimationTrack(
        property: json['property'] as String? ?? '',
        keyframes: ((json['keyframes'] as List?) ?? [])
            .map((k) => Keyframe.fromJson(Map<String, dynamic>.from(k)))
            .toList(),
      );
}
