/// Stage dimensions in logical pixels.
///
/// Per-deck rather than global: a 4:3 import must not resize a 16:9 deck open in
/// another window. EMU conversion happens at the OOXML IO boundary.
class SlideSize {
  static const double defaultWidth = 1600;
  static const double defaultHeight = 900;

  final double width;
  final double height;

  const SlideSize({
    this.width = defaultWidth,
    this.height = defaultHeight,
  });

  /// 4:3 at the same height as the 16:9 default.
  const SlideSize.standard() : width = 1200, height = 900;

  double get aspectRatio => height == 0 ? 0 : width / height;

  bool get isWidescreen => (aspectRatio - 16 / 9).abs() < 0.01;

  SlideSize copyWith({double? width, double? height}) =>
      SlideSize(width: width ?? this.width, height: height ?? this.height);

  Map<String, dynamic> toJson() => {'w': width, 'h': height};

  factory SlideSize.fromJson(Map<String, dynamic> json) {
    final width = (json['w'] as num?)?.toDouble() ?? defaultWidth;
    final height = (json['h'] as num?)?.toDouble() ?? defaultHeight;
    // A zero or negative dimension would make every layout calculation
    // degenerate, so a malformed deck falls back to the default.
    return SlideSize(
      width: width > 0 ? width : defaultWidth,
      height: height > 0 ? height : defaultHeight,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SlideSize && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() => '${width.toStringAsFixed(0)}x${height.toStringAsFixed(0)}';
}
