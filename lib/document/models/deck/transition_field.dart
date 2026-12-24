enum TransitionType {
  none,
  morph,
  fade,
  wipe,
  push,
  cover,
  reveal;

  /// OOXML element local name inside `p:transition`.
  String? get ooxmlTagName => switch (this) {
        none => null,
        morph => 'morph',
        fade => 'fade',
        wipe => 'wipe',
        push => 'push',
        cover => 'cover',
        reveal => 'pull',
      };

  String get label => switch (this) {
        none => 'None',
        morph => 'Morph',
        fade => 'Fade',
        wipe => 'Wipe',
        push => 'Push',
        cover => 'Cover',
        reveal => 'Reveal',
      };

  /// Whether a direction applies. Morph and fade are omnidirectional.
  bool get usesDirection => switch (this) {
        wipe || push || cover || reveal => true,
        none || morph || fade => false,
      };

  static TransitionType fromOoxmlTagName(String? localName) =>
      switch (localName) {
        'morph' => morph,
        'fade' => fade,
        'wipe' => wipe,
        'push' => push,
        'cover' => cover,
        'pull' || 'reveal' => reveal,
        _ => none,
      };

  static TransitionType fromName(String? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return none;
  }
}

/// A slide's outgoing transition.
///
/// `direction` holds the OOXML `@dir` token verbatim so export is lossless even
/// for combinations the renderer approximates.
class TransitionField {
  static const int defaultDurationMs = 500;

  static const Set<String> directions = {
    'l',
    'r',
    'u',
    'd',
    'ld',
    'lu',
    'rd',
    'ru',
  };

  final TransitionType type;
  final String? direction;
  final int durationMs;

  const TransitionField({
    this.type = TransitionType.none,
    this.direction,
    this.durationMs = defaultDurationMs,
  });

  bool get isNone => type == TransitionType.none;

  TransitionField copyWith({
    TransitionType? type,
    String? direction,
    int? durationMs,
    bool clearDirection = false,
  }) =>
      TransitionField(
        type: type ?? this.type,
        direction: clearDirection ? null : (direction ?? this.direction),
        durationMs: durationMs ?? this.durationMs,
      );

  Map<String, dynamic> toJson() => {
        'ty': type.name,
        if (direction != null) 'dir': direction,
        if (durationMs != defaultDurationMs) 'ms': durationMs,
      };

  factory TransitionField.fromJson(Map<String, dynamic> json) {
    final rawDirection = json['dir'] as String?;
    return TransitionField(
      type: TransitionType.fromName(json['ty'] as String?),
      direction:
          directions.contains(rawDirection) ? rawDirection : null,
      durationMs:
          (json['ms'] as num?)?.toInt().clamp(0, 60000) ?? defaultDurationMs,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TransitionField &&
      other.type == type &&
      other.direction == direction &&
      other.durationMs == durationMs;

  @override
  int get hashCode => Object.hash(type, direction, durationMs);
}
