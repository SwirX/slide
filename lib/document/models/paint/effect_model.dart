/// Shadow and glow effects applied to an element.
///
/// Sealed for the same reason as [FillModel]: an unhandled effect kind should
/// fail at compile time in the painter, not silently paint nothing.
sealed class EffectModel {
  const EffectModel();

  String get kind;

  /// True when the painter can skip its `saveLayer`.
  bool get isNoop;

  Map<String, dynamic> toJson();

  static EffectModel fromJson(Map<String, dynamic> json) =>
      switch (json['k'] as String?) {
        OuterShadow.kindName => OuterShadow.fromJson(json),
        InnerShadow.kindName => InnerShadow.fromJson(json),
        _ => const NoEffect(),
      };
}

class NoEffect extends EffectModel {
  static const String kindName = 'none';

  const NoEffect();

  @override
  String get kind => kindName;

  @override
  bool get isNoop => true;

  @override
  Map<String, dynamic> toJson() => const {'k': kindName};

  @override
  bool operator ==(Object other) => other is NoEffect;

  @override
  int get hashCode => kindName.hashCode;
}

/// Drop shadow outside the shape's outline.
///
/// [direction] is degrees clockwise from the positive x axis, matching OOXML
/// `@dir` after `UnitConverter.rotToDeg`. [blur] and [distance] are logical
/// pixels.
class OuterShadow extends EffectModel {
  static const String kindName = 'outer';

  final double blur;
  final double distance;
  final double direction;
  final String colorHex;
  final double alpha;

  const OuterShadow({
    this.blur = 4.0,
    this.distance = 2.0,
    this.direction = 45.0,
    this.colorHex = '#000000',
    this.alpha = 0.4,
  });

  @override
  String get kind => kindName;

  @override
  bool get isNoop => alpha <= 0.0 || (blur <= 0.0 && distance <= 0.0);

  OuterShadow copyWith({
    double? blur,
    double? distance,
    double? direction,
    String? colorHex,
    double? alpha,
  }) =>
      OuterShadow(
        blur: blur ?? this.blur,
        distance: distance ?? this.distance,
        direction: direction ?? this.direction,
        colorHex: colorHex ?? this.colorHex,
        alpha: alpha ?? this.alpha,
      );

  @override
  Map<String, dynamic> toJson() => {
        'k': kindName,
        'bl': blur,
        'd': distance,
        'dir': direction,
        'c': colorHex,
        'a': alpha,
      };

  factory OuterShadow.fromJson(Map<String, dynamic> json) => OuterShadow(
        blur: (json['bl'] as num?)?.toDouble() ?? 4.0,
        distance: (json['d'] as num?)?.toDouble() ?? 2.0,
        direction: (json['dir'] as num?)?.toDouble() ?? 45.0,
        colorHex: json['c'] as String? ?? '#000000',
        alpha: ((json['a'] as num?)?.toDouble() ?? 0.4).clamp(0.0, 1.0),
      );

  @override
  bool operator ==(Object other) =>
      other is OuterShadow &&
      other.blur == blur &&
      other.distance == distance &&
      other.direction == direction &&
      other.colorHex == colorHex &&
      other.alpha == alpha;

  @override
  int get hashCode =>
      Object.hash(kindName, blur, distance, direction, colorHex, alpha);
}

/// Shadow cast inside the shape's outline.
class InnerShadow extends EffectModel {
  static const String kindName = 'inner';

  final double blur;
  final double distance;
  final double direction;
  final String colorHex;
  final double alpha;

  const InnerShadow({
    this.blur = 4.0,
    this.distance = 2.0,
    this.direction = 45.0,
    this.colorHex = '#000000',
    this.alpha = 0.4,
  });

  @override
  String get kind => kindName;

  @override
  bool get isNoop => alpha <= 0.0 || (blur <= 0.0 && distance <= 0.0);

  @override
  Map<String, dynamic> toJson() => {
        'k': kindName,
        'bl': blur,
        'd': distance,
        'dir': direction,
        'c': colorHex,
        'a': alpha,
      };

  factory InnerShadow.fromJson(Map<String, dynamic> json) => InnerShadow(
        blur: (json['bl'] as num?)?.toDouble() ?? 4.0,
        distance: (json['d'] as num?)?.toDouble() ?? 2.0,
        direction: (json['dir'] as num?)?.toDouble() ?? 45.0,
        colorHex: json['c'] as String? ?? '#000000',
        alpha: ((json['a'] as num?)?.toDouble() ?? 0.4).clamp(0.0, 1.0),
      );

  @override
  bool operator ==(Object other) =>
      other is InnerShadow &&
      other.blur == blur &&
      other.distance == distance &&
      other.direction == direction &&
      other.colorHex == colorHex &&
      other.alpha == alpha;

  @override
  int get hashCode =>
      Object.hash(kindName, blur, distance, direction, colorHex, alpha);
}
