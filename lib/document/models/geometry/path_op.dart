/// One segment of a custom shape outline.
///
/// Coordinates are normalized 0..1 relative to the element bounding box, so a
/// freeform path scales with resize instead of needing recomputation.
sealed class PathOp {
  const PathOp();

  String get op;

  Map<String, dynamic> toJson();

  static PathOp fromJson(Map<String, dynamic> json) =>
      switch (json['op'] as String?) {
        MoveTo.opName => MoveTo.fromJson(json),
        LineTo.opName => LineTo.fromJson(json),
        CubicTo.opName => CubicTo.fromJson(json),
        ClosePath.opName => const ClosePath(),
        // A malformed op becomes a close: the path stays valid and the shape
        // still paints as far as it was understood.
        _ => const ClosePath(),
      };

  static List<PathOp> listFromJson(List<dynamic>? source) => [
        for (final entry in source ?? const [])
          PathOp.fromJson(Map<String, dynamic>.from(entry as Map)),
      ];

  static List<Map<String, dynamic>> listToJson(List<PathOp> ops) =>
      [for (final op in ops) op.toJson()];
}

class MoveTo extends PathOp {
  static const String opName = 'm';

  final double x;
  final double y;

  const MoveTo(this.x, this.y);

  @override
  String get op => opName;

  @override
  Map<String, dynamic> toJson() => {'op': opName, 'x': x, 'y': y};

  factory MoveTo.fromJson(Map<String, dynamic> json) => MoveTo(
        (json['x'] as num?)?.toDouble() ?? 0.0,
        (json['y'] as num?)?.toDouble() ?? 0.0,
      );

  @override
  bool operator ==(Object other) =>
      other is MoveTo && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(opName, x, y);
}

class LineTo extends PathOp {
  static const String opName = 'l';

  final double x;
  final double y;

  const LineTo(this.x, this.y);

  @override
  String get op => opName;

  @override
  Map<String, dynamic> toJson() => {'op': opName, 'x': x, 'y': y};

  factory LineTo.fromJson(Map<String, dynamic> json) => LineTo(
        (json['x'] as num?)?.toDouble() ?? 0.0,
        (json['y'] as num?)?.toDouble() ?? 0.0,
      );

  @override
  bool operator ==(Object other) =>
      other is LineTo && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(opName, x, y);
}

/// Cubic bezier. OOXML arcs and quadratics are converted to cubics on import,
/// which is why there is no arc or quadratic variant.
class CubicTo extends PathOp {
  static const String opName = 'c';

  final double x1;
  final double y1;
  final double x2;
  final double y2;
  final double x;
  final double y;

  const CubicTo(this.x1, this.y1, this.x2, this.y2, this.x, this.y);

  @override
  String get op => opName;

  @override
  Map<String, dynamic> toJson() => {
        'op': opName,
        'x1': x1,
        'y1': y1,
        'x2': x2,
        'y2': y2,
        'x': x,
        'y': y,
      };

  factory CubicTo.fromJson(Map<String, dynamic> json) => CubicTo(
        (json['x1'] as num?)?.toDouble() ?? 0.0,
        (json['y1'] as num?)?.toDouble() ?? 0.0,
        (json['x2'] as num?)?.toDouble() ?? 0.0,
        (json['y2'] as num?)?.toDouble() ?? 0.0,
        (json['x'] as num?)?.toDouble() ?? 0.0,
        (json['y'] as num?)?.toDouble() ?? 0.0,
      );

  @override
  bool operator ==(Object other) =>
      other is CubicTo &&
      other.x1 == x1 &&
      other.y1 == y1 &&
      other.x2 == x2 &&
      other.y2 == y2 &&
      other.x == x &&
      other.y == y;

  @override
  int get hashCode => Object.hash(opName, x1, y1, x2, y2, x, y);
}

class ClosePath extends PathOp {
  static const String opName = 'z';

  const ClosePath();

  @override
  String get op => opName;

  @override
  Map<String, dynamic> toJson() => const {'op': opName};

  @override
  bool operator ==(Object other) => other is ClosePath;

  @override
  int get hashCode => opName.hashCode;
}
