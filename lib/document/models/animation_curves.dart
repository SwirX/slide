import 'package:flutter/animation.dart';
import 'package:slide/document/models/easing/easing_curve.dart';

/// A named easing curve stored in a deck.
///
/// Model v2 widened this from four bezier control points to any
/// [EasingCurve], so a deck can carry a spring. The four bezier fields are
/// retained and still written, which is what lets an older build open a deck
/// that uses springs: it reads the bezier approximation and ignores the rest.
class CurveDef {
  final String id;
  final String name;

  /// Bezier control points. For a spring curve these hold the closest bezier
  /// approximation, so a v1 reader degrades rather than failing.
  final double p1x, p1y, p2x, p2y;

  /// The authoritative curve. Null means the bezier fields are authoritative,
  /// which is the case for every curve authored before v2.
  final EasingCurve? easing;

  const CurveDef({
    required this.id,
    required this.name,
    required this.p1x,
    required this.p1y,
    required this.p2x,
    required this.p2y,
    this.easing,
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

  /// Builds a definition from any [EasingCurve], deriving the bezier fallback.
  factory CurveDef.fromEasing({
    required String id,
    required String name,
    required EasingCurve curve,
  }) {
    final fallback = _bezierApproximationOf(curve);
    return CurveDef(
      id: id,
      name: name,
      p1x: fallback.x1,
      p1y: fallback.y1,
      p2x: fallback.x2,
      p2y: fallback.y2,
      easing: curve,
    );
  }

  /// The curve to evaluate: the v2 easing when present, else the bezier fields.
  EasingCurve get effectiveEasing =>
      easing ?? BezierEasing(BezierCurve(x1: p1x, y1: p1y, x2: p2x, y2: p2y));

  bool get isSpring => easing is SpringEasing;

  /// Flutter [Curve] adapter, so existing callers keep working.
  Curve get cubic => _EasingCurveAdapter(effectiveEasing);

  /// Nearest single cubic to [curve].
  ///
  /// For a bezier this is exact. For a spring it is a rough stand-in: a spring
  /// crosses its target several times and a cubic cannot, so the approximation
  /// only exists to keep older readers from breaking, never to render with.
  static BezierCurve _bezierApproximationOf(EasingCurve curve) =>
      switch (curve) {
        BezierEasing(:final curve) => curve,
        SpringEasing(:final curve) =>
          curve.isUnderdamped ? BezierCurve.backOut : BezierCurve.easeOut,
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'p1x': p1x,
        'p1y': p1y,
        'p2x': p2x,
        'p2y': p2y,
        if (easing != null) 'easing': easing!.toJson(),
      };

  factory CurveDef.fromJson(Map<String, dynamic> json) => CurveDef(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        p1x: (json['p1x'] as num?)?.toDouble() ?? 0,
        p1y: (json['p1y'] as num?)?.toDouble() ?? 0,
        p2x: (json['p2x'] as num?)?.toDouble() ?? 0,
        p2y: (json['p2y'] as num?)?.toDouble() ?? 1,
        easing: json['easing'] is Map
            ? EasingCurve.fromJson(
                Map<String, dynamic>.from(json['easing'] as Map))
            : null,
      );

  CurveDef copyWith({String? name, EasingCurve? curve}) {
    if (curve == null) {
      return CurveDef(
        id: id,
        name: name ?? this.name,
        p1x: p1x,
        p1y: p1y,
        p2x: p2x,
        p2y: p2y,
        easing: easing,
      );
    }
    return CurveDef.fromEasing(
      id: id,
      name: name ?? this.name,
      curve: curve,
    );
  }
}

/// Presents an [EasingCurve] as a Flutter [Curve].
class _EasingCurveAdapter extends Curve {
  const _EasingCurveAdapter(this.easing);

  final EasingCurve easing;

  @override
  double transformInternal(double t) => easing.transform(t);
}

/// Curves shipped with the app.
///
/// The bezier set keeps its original ids so decks that reference them still
/// resolve. The spring entries are new in v2 and carry a real spring rather
/// than the bezier fake the old 'elastic' presets used.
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
    id: 'expoOut',
    name: 'Expo Out',
    p1x: 0.16,
    p1y: 1,
    p2x: 0.3,
    p2y: 1,
  ),
  CurveDef(
    id: 'backOut',
    name: 'Back Out',
    p1x: 0.34,
    p1y: 1.56,
    p2x: 0.64,
    p2y: 1,
  ),
  // Retained ids from v1. These were bezier fakes of elastic motion; they now
  // resolve to real springs, which is why each keeps its bezier fallback.
  CurveDef(
    id: 'snappy',
    name: 'Snappy',
    p1x: 0.2,
    p1y: 1.2,
    p2x: 0.4,
    p2y: 1,
    easing: SpringEasing(SpringCurve.snappy),
  ),
  CurveDef(
    id: 'overshoot',
    name: 'Overshoot',
    p1x: 0.25,
    p1y: 1.6,
    p2x: 0.5,
    p2y: 1,
    easing: SpringEasing(SpringCurve.gentle),
  ),
  CurveDef(
    id: 'bouncy',
    name: 'Bouncy',
    p1x: 0.35,
    p1y: 2.0,
    p2x: 0.55,
    p2y: 0.95,
    easing: SpringEasing(SpringCurve.bouncy),
  ),
  CurveDef(
    id: 'springy',
    name: 'Springy',
    p1x: 0.15,
    p1y: 1.75,
    p2x: 0.25,
    p2y: 1.05,
    easing: SpringEasing(SpringCurve.wobbly),
  ),
  CurveDef(
    id: 'elastic',
    name: 'Elastic',
    p1x: 0.2,
    p1y: 1.4,
    p2x: 0.4,
    p2y: 1,
    easing: SpringEasing(SpringCurve.elastic),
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

/// Resolves [id] to a curve, falling back to linear rather than null.
///
/// The evaluator ran `findCurve(...)?.cubic.transform(local) ?? local`, which
/// silently degraded a missing custom curve to linear on every frame. This makes
/// the fallback explicit and keeps the hot path free of null checks.
EasingCurve resolveEasing(String id, {List<CurveDef> extra = const []}) =>
    findCurve(id, extra: extra)?.effectiveEasing ??
    const BezierEasing(BezierCurve.linear);
