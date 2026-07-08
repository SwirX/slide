import 'package:flutter/animation.dart';

/// A named easing curve stored as cubic-bezier control points, mirroring the
/// CSS timing-function model so curves stay portable inside deck files.
class CurveDef {
  final String id;
  final String name;
  final double p1x, p1y, p2x, p2y;

  const CurveDef({
    required this.id,
    required this.name,
    required this.p1x,
    required this.p1y,
    required this.p2x,
    required this.p2y,
  });

  const CurveDef.linear()
      : this(
          id: 'linear',
          name: 'Linear',
          p1x: 0,
          p1y: 0,
          p2x: 1,
          p2y: 1,
        );

  Cubic get cubic => Cubic(p1x, p1y, p2x, p2y);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'p1x': p1x,
        'p1y': p1y,
        'p2x': p2x,
        'p2y': p2y,
      };

  factory CurveDef.fromJson(Map<String, dynamic> json) => CurveDef(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        p1x: (json['p1x'] as num?)?.toDouble() ?? 0,
        p1y: (json['p1y'] as num?)?.toDouble() ?? 0,
        p2x: (json['p2x'] as num?)?.toDouble() ?? 0,
        p2y: (json['p2y'] as num?)?.toDouble() ?? 1,
      );
}

/// Curves shipped with the app: four conventional eases and four
/// spring-flavored ones that overshoot like elastic motion.
const List<CurveDef> kBuiltInCurves = [
  CurveDef.linear(),
  CurveDef(
    id: 'easeIn',
    name: 'Ease In',
    p1x: 0.42,
    p1y: 0,
    p2x: 1,
    p2y: 1,
  ),
  CurveDef(
    id: 'easeOut',
    name: 'Ease Out',
    p1x: 0,
    p1y: 0,
    p2x: 0.58,
    p2y: 1,
  ),
  CurveDef(
    id: 'easeInOut',
    name: 'Ease In Out',
    p1x: 0.42,
    p1y: 0,
    p2x: 0.58,
    p2y: 1,
  ),
  CurveDef(
    id: 'snappy',
    name: 'Snappy (elastic)',
    p1x: 0.2,
    p1y: 1.2,
    p2x: 0.4,
    p2y: 1,
  ),
  CurveDef(
    id: 'overshoot',
    name: 'Overshoot (elastic)',
    p1x: 0.25,
    p1y: 1.6,
    p2x: 0.5,
    p2y: 1,
  ),
  CurveDef(
    id: 'bouncy',
    name: 'Bouncy (elastic)',
    p1x: 0.35,
    p1y: 2.0,
    p2x: 0.55,
    p2y: 0.95,
  ),
  CurveDef(
    id: 'springy',
    name: 'Springy (elastic)',
    p1x: 0.15,
    p1y: 1.75,
    p2x: 0.25,
    p2y: 1.05,
  ),
];

CurveDef? findCurve(String id, {List<CurveDef> extra = const []}) {
  for (final c in kBuiltInCurves) {
    if (c.id == id) return c;
  }
  for (final c in extra) {
    if (c.id == id) return c;
  }
  return null;
}
