/// Bullet or numbering configuration for a paragraph.
///
/// `numType` holds the OOXML autonumber scheme verbatim (`arabicPeriod`,
/// `alphaLcParenR`, and so on) even when the renderer approximates it, so
/// export can emit the scheme the deck was authored with.
class BulletConfig {
  static const String none = 'buNone';
  static const String characterType = 'buChar';
  static const String autoNumberType = 'buAutoNum';

  static const Set<String> types = {none, characterType, autoNumberType};

  final String type;
  final String? char;
  final String? numType;
  final int? startAt;

  const BulletConfig({
    this.type = none,
    this.char,
    this.numType,
    this.startAt,
  });

  const BulletConfig.character(String glyph)
      : type = characterType,
        char = glyph,
        numType = null,
        startAt = null;

  const BulletConfig.autoNumber({String scheme = 'arabicPeriod', int start = 1})
      : type = autoNumberType,
        char = null,
        numType = scheme,
        startAt = start;

  const BulletConfig.suppressed()
      : type = none,
        char = null,
        numType = null,
        startAt = null;

  bool get isVisible => type != none;

  bool get isCharacter => type == characterType;

  bool get isAutoNumbered => type == autoNumberType;

  BulletConfig copyWith({
    String? type,
    String? char,
    String? numType,
    int? startAt,
  }) =>
      BulletConfig(
        type: type ?? this.type,
        char: char ?? this.char,
        numType: numType ?? this.numType,
        startAt: startAt ?? this.startAt,
      );

  Map<String, dynamic> toJson() => {
        'ty': type,
        if (char != null) 'ch': char,
        if (numType != null) 'nt': numType,
        if (startAt != null) 'sa': startAt,
      };

  factory BulletConfig.fromJson(Map<String, dynamic> json) {
    final rawType = json['ty'] as String?;
    return BulletConfig(
      // An unrecognised type degrades to no bullet rather than throwing: a
      // malformed deck should still open.
      type: types.contains(rawType) ? rawType! : none,
      char: json['ch'] as String?,
      numType: json['nt'] as String?,
      startAt: (json['sa'] as num?)?.toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BulletConfig &&
      other.type == type &&
      other.char == char &&
      other.numType == numType &&
      other.startAt == startAt;

  @override
  int get hashCode => Object.hash(type, char, numType, startAt);
}
