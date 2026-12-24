/// How a text body reacts when its content overflows the shape.
///
/// Both scale factors are multipliers in 0..1 even though OOXML persists them
/// as per-mille integers; the conversion lives in `UnitConverter.pctToDouble`.
class AutofitConfig {
  /// `a:noAutofit`: text is clipped.
  static const String modeNone = 'none';

  /// `a:normAutofit`: text shrinks to fit, scale factors recorded.
  static const String modeShrink = 'shrink';

  /// `a:spAutoFit`: the shape grows to fit the text.
  static const String modeAutoSize = 'autoSize';

  static const Set<String> modes = {modeNone, modeShrink, modeAutoSize};

  final String mode;
  final double fontScale;
  final double lineSpacingReduction;

  const AutofitConfig({
    this.mode = modeNone,
    this.fontScale = 1.0,
    this.lineSpacingReduction = 1.0,
  });

  bool get shrinksText => mode == modeShrink;

  bool get growsShape => mode == modeAutoSize;

  /// Effective size for a run authored at [baseFontSize].
  double scaledFontSize(num baseFontSize) =>
      shrinksText ? baseFontSize * fontScale : baseFontSize.toDouble();

  AutofitConfig copyWith({
    String? mode,
    double? fontScale,
    double? lineSpacingReduction,
  }) =>
      AutofitConfig(
        mode: mode ?? this.mode,
        fontScale: fontScale ?? this.fontScale,
        lineSpacingReduction:
            lineSpacingReduction ?? this.lineSpacingReduction,
      );

  Map<String, dynamic> toJson() => {
        'm': mode,
        if (fontScale != 1.0) 'fs': fontScale,
        if (lineSpacingReduction != 1.0) 'lsr': lineSpacingReduction,
      };

  factory AutofitConfig.fromJson(Map<String, dynamic> json) {
    final rawMode = json['m'] as String?;
    return AutofitConfig(
      mode: modes.contains(rawMode) ? rawMode! : modeNone,
      // Clamped because a malformed deck reporting 0 would erase the text.
      fontScale: ((json['fs'] as num?)?.toDouble() ?? 1.0).clamp(0.05, 1.0),
      lineSpacingReduction:
          ((json['lsr'] as num?)?.toDouble() ?? 1.0).clamp(0.05, 1.0),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AutofitConfig &&
      other.mode == mode &&
      other.fontScale == fontScale &&
      other.lineSpacingReduction == lineSpacingReduction;

  @override
  int get hashCode => Object.hash(mode, fontScale, lineSpacingReduction);
}
