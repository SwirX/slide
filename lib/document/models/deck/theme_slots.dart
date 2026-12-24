import 'package:slide/document/models/deck/slide_size.dart';

/// Deck-wide theme values resolved from the OOXML theme part.
///
/// Colour slots are stored under their OOXML names so a run referencing
/// `accent1` resolves without an intermediate vocabulary.
class ThemeSlots {
  /// The twelve OOXML `a:clrScheme` slots.
  static const List<String> colorSlotNames = [
    'dk1',
    'lt1',
    'dk2',
    'lt2',
    'accent1',
    'accent2',
    'accent3',
    'accent4',
    'accent5',
    'accent6',
    'hlink',
    'folHlink',
  ];

  static const String majorFontKey = 'major';
  static const String minorFontKey = 'minor';

  final Map<String, String> clrScheme;
  final Map<String, String> fontScheme;
  final SlideSize slideSize;

  const ThemeSlots({
    this.clrScheme = const {},
    this.fontScheme = const {},
    this.slideSize = const SlideSize(),
  });

  String? colorFor(String slot) => clrScheme[slot];

  /// Accent colours in slot order, for cycling chart series and diagram nodes.
  List<String> get accents => [
        for (var index = 1; index <= 6; index++)
          if (clrScheme['accent$index'] != null) clrScheme['accent$index']!,
      ];

  String? get majorFont => fontScheme[majorFontKey];

  String? get minorFont => fontScheme[minorFontKey];

  bool get isEmpty => clrScheme.isEmpty && fontScheme.isEmpty;

  ThemeSlots copyWith({
    Map<String, String>? clrScheme,
    Map<String, String>? fontScheme,
    SlideSize? slideSize,
  }) =>
      ThemeSlots(
        clrScheme: clrScheme ?? this.clrScheme,
        fontScheme: fontScheme ?? this.fontScheme,
        slideSize: slideSize ?? this.slideSize,
      );

  Map<String, dynamic> toJson() => {
        if (clrScheme.isNotEmpty) 'clr': clrScheme,
        if (fontScheme.isNotEmpty) 'fnt': fontScheme,
        'size': slideSize.toJson(),
      };

  factory ThemeSlots.fromJson(Map<String, dynamic> json) => ThemeSlots(
        clrScheme: _stringMap(json['clr']),
        fontScheme: _stringMap(json['fnt']),
        slideSize: json['size'] is Map
            ? SlideSize.fromJson(Map<String, dynamic>.from(json['size'] as Map))
            : const SlideSize(),
      );

  static Map<String, String> _stringMap(Object? source) {
    if (source is! Map) return const {};
    return {
      for (final entry in source.entries)
        entry.key.toString(): entry.value.toString(),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is ThemeSlots &&
      other.slideSize == slideSize &&
      _mapsEqual(other.clrScheme, clrScheme) &&
      _mapsEqual(other.fontScheme, fontScheme);

  static bool _mapsEqual(Map<String, String> a, Map<String, String> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(slideSize, clrScheme.length, fontScheme.length);
}
