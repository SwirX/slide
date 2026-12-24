/// Character-level formatting for one [TextRun].
///
/// `colorHex` and `latinFont` are nullable because null means "inherit from the
/// theme or the placeholder", which is distinct from any concrete value.
class RunStyle {
  final int fontSize;
  final String fontFamily;
  final int fontWeight;
  final bool italic;
  final bool underline;
  final bool strikethrough;
  final String? colorHex;

  /// Original OOXML `a:latin@typeface`, kept even when the app substituted a
  /// locally available family for rendering, so export stays faithful.
  final String? latinFont;

  const RunStyle({
    this.fontSize = 16,
    this.fontFamily = 'Inter',
    this.fontWeight = 400,
    this.italic = false,
    this.underline = false,
    this.strikethrough = false,
    this.colorHex,
    this.latinFont,
  });

  bool get isBold => fontWeight >= 600;

  RunStyle copyWith({
    int? fontSize,
    String? fontFamily,
    int? fontWeight,
    bool? italic,
    bool? underline,
    bool? strikethrough,
    String? colorHex,
    String? latinFont,
    bool clearColor = false,
    bool clearLatinFont = false,
  }) =>
      RunStyle(
        fontSize: fontSize ?? this.fontSize,
        fontFamily: fontFamily ?? this.fontFamily,
        fontWeight: fontWeight ?? this.fontWeight,
        italic: italic ?? this.italic,
        underline: underline ?? this.underline,
        strikethrough: strikethrough ?? this.strikethrough,
        colorHex: clearColor ? null : (colorHex ?? this.colorHex),
        latinFont: clearLatinFont ? null : (latinFont ?? this.latinFont),
      );

  Map<String, dynamic> toJson() => {
        'sz': fontSize,
        'ff': fontFamily,
        'fw': fontWeight,
        if (italic) 'i': true,
        if (underline) 'u': true,
        if (strikethrough) 'st': true,
        if (colorHex != null) 'c': colorHex,
        if (latinFont != null) 'lf': latinFont,
      };

  factory RunStyle.fromJson(Map<String, dynamic> json) => RunStyle(
        fontSize: (json['sz'] as num?)?.toInt() ?? 16,
        fontFamily: json['ff'] as String? ?? 'Inter',
        fontWeight: (json['fw'] as num?)?.toInt() ?? 400,
        italic: json['i'] as bool? ?? false,
        underline: json['u'] as bool? ?? false,
        strikethrough: json['st'] as bool? ?? false,
        colorHex: json['c'] as String?,
        latinFont: json['lf'] as String?,
      );

  @override
  bool operator ==(Object other) =>
      other is RunStyle &&
      other.fontSize == fontSize &&
      other.fontFamily == fontFamily &&
      other.fontWeight == fontWeight &&
      other.italic == italic &&
      other.underline == underline &&
      other.strikethrough == strikethrough &&
      other.colorHex == colorHex &&
      other.latinFont == latinFont;

  @override
  int get hashCode => Object.hash(
        fontSize,
        fontFamily,
        fontWeight,
        italic,
        underline,
        strikethrough,
        colorHex,
        latinFont,
      );
}
