/// A single keyframe on an animation track.
///
/// [timeMs] positions the frame inside its parent animation timeline.
/// Numeric properties store [value]; color properties store [colorHex] so a
/// track can carry either without generics leaking into persistence.
class Keyframe {
  final double timeMs;
  final double value;
  final String? colorHex;

  /// Easing applied between the previous keyframe and this one; references
  /// a built-in preset id or a deck-defined custom curve id.
  final String easingId;

  const Keyframe({
    required this.timeMs,
    required this.value,
    this.colorHex,
    this.easingId = 'linear',
  });

  Keyframe copyWith({
    double? timeMs,
    double? value,
    String? colorHex,
    String? easingId,
  }) =>
      Keyframe(
        timeMs: timeMs ?? this.timeMs,
        value: value ?? this.value,
        colorHex: colorHex ?? this.colorHex,
        easingId: easingId ?? this.easingId,
      );

  Map<String, dynamic> toJson() => {
        'timeMs': timeMs,
        'value': value,
        if (colorHex != null) 'colorHex': colorHex,
        'easingId': easingId,
      };

  factory Keyframe.fromJson(Map<String, dynamic> json) => Keyframe(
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
