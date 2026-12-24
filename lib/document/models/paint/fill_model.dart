/// One stop in a gradient fill.
class GradientStop {
  final double position;
  final String colorHex;
  final double alpha;

  const GradientStop({
    required this.position,
    required this.colorHex,
    this.alpha = 1.0,
  });

  GradientStop copyWith({double? position, String? colorHex, double? alpha}) =>
      GradientStop(
        position: position ?? this.position,
        colorHex: colorHex ?? this.colorHex,
        alpha: alpha ?? this.alpha,
      );

  Map<String, dynamic> toJson() => {
        'p': position,
        'c': colorHex,
        if (alpha != 1.0) 'a': alpha,
      };

  factory GradientStop.fromJson(Map<String, dynamic> json) => GradientStop(
        position: ((json['p'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
        colorHex: json['c'] as String? ?? '#000000',
        alpha: ((json['a'] as num?)?.toDouble() ?? 1.0).clamp(0.0, 1.0),
      );

  @override
  bool operator ==(Object other) =>
      other is GradientStop &&
      other.position == position &&
      other.colorHex == colorHex &&
      other.alpha == alpha;

  @override
  int get hashCode => Object.hash(position, colorHex, alpha);
}

enum TileMode {
  stretch,
  tile,
  tileMirror;

  static TileMode fromName(String? name) => values.firstWhere(
        (mode) => mode.name == name,
        orElse: () => TileMode.stretch,
      );
}

/// How a shape, cell or slide background is filled.
///
/// Sealed so the painter's switch is exhaustive: adding a fill kind without
/// teaching the painter about it becomes a compile error rather than a blank
/// shape at runtime.
sealed class FillModel {
  const FillModel();

  /// Discriminator written to JSON.
  String get kind;

  Map<String, dynamic> toJson();

  static FillModel fromJson(Map<String, dynamic> json) =>
      switch (json['k'] as String?) {
        SolidFill.kindName => SolidFill.fromJson(json),
        GradientFill.kindName => GradientFill.fromJson(json),
        PatternFill.kindName => PatternFill.fromJson(json),
        PictureFill.kindName => PictureFill.fromJson(json),
        // An unknown kind degrades to transparent so the element still lays out.
        _ => const SolidFill(colorHex: '#000000', alpha: 0.0),
      };
}

class SolidFill extends FillModel {
  static const String kindName = 'solid';

  final String colorHex;
  final double alpha;

  const SolidFill({required this.colorHex, this.alpha = 1.0});

  bool get isTransparent => alpha <= 0.0;

  @override
  String get kind => kindName;

  @override
  Map<String, dynamic> toJson() => {
        'k': kindName,
        'c': colorHex,
        if (alpha != 1.0) 'a': alpha,
      };

  factory SolidFill.fromJson(Map<String, dynamic> json) => SolidFill(
        colorHex: json['c'] as String? ?? '#000000',
        alpha: ((json['a'] as num?)?.toDouble() ?? 1.0).clamp(0.0, 1.0),
      );

  @override
  bool operator ==(Object other) =>
      other is SolidFill && other.colorHex == colorHex && other.alpha == alpha;

  @override
  int get hashCode => Object.hash(kindName, colorHex, alpha);
}

class GradientFill extends FillModel {
  static const String kindName = 'grad';

  static const String linear = 'linear';
  static const String radial = 'radial';
  static const String rectangular = 'rect';
  static const String pathShaped = 'path';

  static const Set<String> types = {linear, radial, rectangular, pathShaped};

  final String type;

  /// Degrees clockwise from the positive x axis.
  final double angle;
  final List<GradientStop> stops;
  final TileMode tile;

  const GradientFill({
    this.type = linear,
    this.angle = 0.0,
    this.stops = const [],
    this.tile = TileMode.stretch,
  });

  @override
  String get kind => kindName;

  @override
  Map<String, dynamic> toJson() => {
        'k': kindName,
        'ty': type,
        'ang': angle,
        'gs': [for (final stop in stops) stop.toJson()],
        if (tile != TileMode.stretch) 'tile': tile.name,
      };

  factory GradientFill.fromJson(Map<String, dynamic> json) {
    final rawType = json['ty'] as String?;
    return GradientFill(
      type: types.contains(rawType) ? rawType! : linear,
      angle: (json['ang'] as num?)?.toDouble() ?? 0.0,
      stops: [
        for (final stop in (json['gs'] as List?) ?? const [])
          GradientStop.fromJson(Map<String, dynamic>.from(stop as Map)),
      ],
      tile: TileMode.fromName(json['tile'] as String?),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GradientFill &&
      other.type == type &&
      other.angle == angle &&
      other.tile == tile &&
      _stopsEqual(other.stops, stops);

  static bool _stopsEqual(List<GradientStop> a, List<GradientStop> b) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(kindName, type, angle, tile, stops.length);
}

class PatternFill extends FillModel {
  static const String kindName = 'patt';

  /// OOXML `a:pattFill@prst`, kept verbatim so export is lossless even when the
  /// painter approximates the pattern.
  final String type;
  final String fgHex;
  final String bgHex;

  const PatternFill({
    required this.type,
    required this.fgHex,
    required this.bgHex,
  });

  @override
  String get kind => kindName;

  @override
  Map<String, dynamic> toJson() => {
        'k': kindName,
        'ty': type,
        'fg': fgHex,
        'bg': bgHex,
      };

  factory PatternFill.fromJson(Map<String, dynamic> json) => PatternFill(
        type: json['ty'] as String? ?? 'pct50',
        fgHex: json['fg'] as String? ?? '#000000',
        bgHex: json['bg'] as String? ?? '#FFFFFF',
      );

  @override
  bool operator ==(Object other) =>
      other is PatternFill &&
      other.type == type &&
      other.fgHex == fgHex &&
      other.bgHex == bgHex;

  @override
  int get hashCode => Object.hash(kindName, type, fgHex, bgHex);
}

class PictureFill extends FillModel {
  static const String kindName = 'pic';

  static const String modeStretch = 'stretch';
  static const String modeTile = 'tile';

  /// `DeckAsset` id, matching the existing asset pipeline.
  final String assetRef;
  final String mode;

  const PictureFill({required this.assetRef, this.mode = modeStretch});

  @override
  String get kind => kindName;

  @override
  Map<String, dynamic> toJson() => {
        'k': kindName,
        'ref': assetRef,
        if (mode != modeStretch) 'm': mode,
      };

  factory PictureFill.fromJson(Map<String, dynamic> json) => PictureFill(
        assetRef: json['ref'] as String? ?? '',
        mode: json['m'] as String? ?? modeStretch,
      );

  @override
  bool operator ==(Object other) =>
      other is PictureFill &&
      other.assetRef == assetRef &&
      other.mode == mode;

  @override
  int get hashCode => Object.hash(kindName, assetRef, mode);
}
