import 'dart:math' as math;

/// A cubic bezier easing curve, editable by dragging two control points.
///
/// Stored as the four control-point coordinates OOXML and CSS both use, so a
/// curve authored here round-trips through either without conversion.
///
/// The two anchors are fixed at (0,0) and (1,1). Control-point x is clamped to
/// 0..1 because a bezier with x outside that range is not a function of time and
/// cannot be evaluated; y is deliberately unclamped so overshoot and anticipation
/// are expressible.
class BezierCurve {
  const BezierCurve({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
  });

  final double x1;
  final double y1;
  final double x2;
  final double y2;

  static const BezierCurve linear =
      BezierCurve(x1: 0, y1: 0, x2: 1, y2: 1);

  static const BezierCurve ease =
      BezierCurve(x1: 0.25, y1: 0.1, x2: 0.25, y2: 1);

  static const BezierCurve easeIn =
      BezierCurve(x1: 0.42, y1: 0, x2: 1, y2: 1);

  static const BezierCurve easeOut =
      BezierCurve(x1: 0, y1: 0, x2: 0.58, y2: 1);

  static const BezierCurve easeInOut =
      BezierCurve(x1: 0.42, y1: 0, x2: 0.58, y2: 1);

  /// Overshoots past the target then settles, the classic "back" ease.
  static const BezierCurve backOut =
      BezierCurve(x1: 0.34, y1: 1.56, x2: 0.64, y2: 1);

  static const BezierCurve backIn =
      BezierCurve(x1: 0.36, y1: 0, x2: 0.66, y2: -0.56);

  static const BezierCurve backInOut =
      BezierCurve(x1: 0.68, y1: -0.6, x2: 0.32, y2: 1.6);

  /// Slow start, hard finish.
  static const BezierCurve expoIn =
      BezierCurve(x1: 0.7, y1: 0, x2: 0.84, y2: 0);

  static const BezierCurve expoOut =
      BezierCurve(x1: 0.16, y1: 1, x2: 0.3, y2: 1);

  static const BezierCurve circOut =
      BezierCurve(x1: 0, y1: 0.55, x2: 0.45, y2: 1);

  bool get isLinear => this == linear;

  /// True when the curve leaves the 0..1 band, which means the property
  /// overshoots its target before settling.
  bool get overshoots => y1 < 0 || y1 > 1 || y2 < 0 || y2 > 1;

  BezierCurve copyWith({double? x1, double? y1, double? x2, double? y2}) =>
      BezierCurve(
        x1: (x1 ?? this.x1).clamp(0.0, 1.0),
        y1: y1 ?? this.y1,
        x2: (x2 ?? this.x2).clamp(0.0, 1.0),
        y2: y2 ?? this.y2,
      );

  /// Moves the first control point, clamping x into the valid domain.
  BezierCurve withFirstControl(double x, double y) =>
      copyWith(x1: x, y1: y);

  BezierCurve withSecondControl(double x, double y) =>
      copyWith(x2: x, y2: y);

  /// Evaluates the curve at [t] in 0..1.
  ///
  /// Solves x(s) = t for the bezier parameter s, then returns y(s). Newton's
  /// method converges in two or three iterations across the whole domain;
  /// bisection is the fallback for the near-vertical segments where the
  /// derivative approaches zero and Newton would overshoot.
  double transform(double t) {
    if (t <= 0) return 0;
    if (t >= 1) return 1;
    return _sampleY(_solveForT(t));
  }

  double _sampleX(double s) {
    final oneMinus = 1 - s;
    return 3 * oneMinus * oneMinus * s * x1 +
        3 * oneMinus * s * s * x2 +
        s * s * s;
  }

  double _sampleY(double s) {
    final oneMinus = 1 - s;
    return 3 * oneMinus * oneMinus * s * y1 +
        3 * oneMinus * s * s * y2 +
        s * s * s;
  }

  double _sampleDerivativeX(double s) {
    final oneMinus = 1 - s;
    return 3 * oneMinus * oneMinus * x1 +
        6 * oneMinus * s * (x2 - x1) +
        3 * s * s * (1 - x2);
  }

  static const double _epsilon = 1e-6;
  static const int _newtonIterations = 8;
  static const int _bisectionIterations = 32;

  double _solveForT(double x) {
    var guess = x;
    for (var i = 0; i < _newtonIterations; i++) {
      final currentX = _sampleX(guess) - x;
      if (currentX.abs() < _epsilon) return guess;
      final derivative = _sampleDerivativeX(guess);
      if (derivative.abs() < _epsilon) break;
      guess -= currentX / derivative;
    }

    var low = 0.0;
    var high = 1.0;
    guess = x;
    for (var i = 0; i < _bisectionIterations; i++) {
      final currentX = _sampleX(guess);
      if ((currentX - x).abs() < _epsilon) return guess;
      if (currentX > x) {
        high = guess;
      } else {
        low = guess;
      }
      guess = (low + high) / 2;
    }
    return guess;
  }

  Map<String, dynamic> toJson() => {
        'x1': x1,
        'y1': y1,
        'x2': x2,
        'y2': y2,
      };

  factory BezierCurve.fromJson(Map<String, dynamic> json) => BezierCurve(
        x1: ((json['x1'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0),
        y1: (json['y1'] as num?)?.toDouble() ?? 0,
        x2: ((json['x2'] as num?)?.toDouble() ?? 1).clamp(0.0, 1.0),
        y2: (json['y2'] as num?)?.toDouble() ?? 1,
      );

  /// CSS form, which is also what most animation tools accept on paste.
  String toCssString() => 'cubic-bezier('
      '${_trim(x1)}, ${_trim(y1)}, ${_trim(x2)}, ${_trim(y2)})';

  static String _trim(double value) {
    final rounded = (value * 1000).round() / 1000;
    return rounded == rounded.roundToDouble()
        ? rounded.toStringAsFixed(0)
        : rounded.toString();
  }

  /// Parses `cubic-bezier(a, b, c, d)`, returning null on anything else.
  static BezierCurve? tryParseCss(String source) {
    final match = RegExp(
      r'cubic-bezier\(\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*,'
      r'\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*\)',
    ).firstMatch(source.trim().toLowerCase());
    if (match == null) return null;

    final values = [
      for (var group = 1; group <= 4; group++)
        double.tryParse(match.group(group)!),
    ];
    if (values.any((value) => value == null)) return null;

    return BezierCurve(
      x1: values[0]!.clamp(0.0, 1.0),
      y1: values[1]!,
      x2: values[2]!.clamp(0.0, 1.0),
      y2: values[3]!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BezierCurve &&
      other.x1 == x1 &&
      other.y1 == y1 &&
      other.x2 == x2 &&
      other.y2 == y2;

  @override
  int get hashCode => Object.hash(x1, y1, x2, y2);

  @override
  String toString() => toCssString();
}

/// A damped-spring easing curve.
///
/// A separate mode rather than another bezier because bounce and elastic motion
/// cannot be expressed by a single cubic segment at all: they cross the target
/// value several times, and a cubic bezier crosses at most once. Solving the
/// spring analytically gives real bounce with three intuitive dials.
class SpringCurve {
  const SpringCurve({
    this.stiffness = 180,
    this.damping = 12,
    this.mass = 1,
    this.mode = SpringMode.spring,
    this.bounces = 3,
  });

  /// Higher is a faster, tighter motion.
  final double stiffness;

  /// Higher settles sooner. Below the critical value the motion oscillates.
  final double damping;

  final double mass;

  final SpringMode mode;

  /// Visible bounces for [SpringMode.bounce], which is authored by count rather
  /// than by damping because "three bounces" is what an animator asks for.
  final int bounces;

  static const SpringCurve gentle =
      SpringCurve(stiffness: 120, damping: 14);

  static const SpringCurve snappy =
      SpringCurve(stiffness: 260, damping: 18);

  static const SpringCurve wobbly =
      SpringCurve(stiffness: 180, damping: 8);

  static const SpringCurve bouncy =
      SpringCurve(mode: SpringMode.bounce, bounces: 3);

  static const SpringCurve elastic =
      SpringCurve(mode: SpringMode.elastic, stiffness: 200, damping: 5);

  /// Damping at which the motion just fails to oscillate.
  double get criticalDamping => 2 * math.sqrt(stiffness * mass);

  bool get isUnderdamped => damping < criticalDamping;

  /// Undamped angular frequency.
  double get omega => math.sqrt(stiffness / mass);

  /// Damping ratio: below 1 oscillates, 1 is critical, above 1 crawls in.
  double get dampingRatio => damping / criticalDamping;

  SpringCurve copyWith({
    double? stiffness,
    double? damping,
    double? mass,
    SpringMode? mode,
    int? bounces,
  }) =>
      SpringCurve(
        // Clamped so the solver cannot be handed a zero or negative system,
        // which would divide by zero or produce NaN.
        stiffness: (stiffness ?? this.stiffness).clamp(1.0, 1000.0),
        damping: (damping ?? this.damping).clamp(0.5, 100.0),
        mass: (mass ?? this.mass).clamp(0.1, 20.0),
        mode: mode ?? this.mode,
        bounces: (bounces ?? this.bounces).clamp(1, 8),
      );

  /// Evaluates the curve at [t] in 0..1.
  double transform(double t) {
    if (t <= 0) return 0;
    if (t >= 1) return 1;
    return switch (mode) {
      SpringMode.spring => _spring(t),
      SpringMode.bounce => _bounce(t),
      SpringMode.elastic => _elastic(t),
    };
  }

  /// Closed-form damped harmonic oscillator.
  ///
  /// Three regimes, because the underdamped solution divides by a damped
  /// frequency that is zero at critical damping and imaginary above it.
  double _spring(double t) {
    final ratio = dampingRatio;
    final w = omega;

    if (ratio < 1) {
      final damped = w * math.sqrt(1 - ratio * ratio);
      final decay = math.exp(-ratio * w * t);
      return 1 -
          decay *
              (math.cos(damped * t) +
                  (ratio * w / damped) * math.sin(damped * t));
    }

    if (ratio == 1) {
      return 1 - math.exp(-w * t) * (1 + w * t);
    }

    final root = w * math.sqrt(ratio * ratio - 1);
    final decay = math.exp(-ratio * w * t);
    return 1 -
        decay *
            (_cosh(root * t) + (ratio * w / root) * _sinh(root * t));
  }

  /// Ball-drop bounce: each arc is shorter and lower than the last.
  ///
  /// Built from explicit arcs rather than from a decaying sine so the value
  /// touches exactly 1 at each landing, which is what makes it read as a bounce
  /// against a floor rather than as a wobble.
  double _bounce(double t) {
    // Arc widths fall off geometrically; the sum is normalised to 1.
    const falloff = 0.5;
    var widths = <double>[];
    var total = 0.0;
    for (var index = 0; index < bounces + 1; index++) {
      final width = math.pow(falloff, index).toDouble();
      widths.add(width);
      total += width;
    }
    widths = [for (final width in widths) width / total];

    var start = 0.0;
    for (var index = 0; index < widths.length; index++) {
      final width = widths[index];
      if (t > start + width && index < widths.length - 1) {
        start += width;
        continue;
      }

      final local = ((t - start) / width).clamp(0.0, 1.0);
      if (index == 0) {
        // Opening fall: accelerate into the first landing.
        return local * local;
      }

      // Each later arc peaks at a decreasing height.
      final peak = math.pow(falloff, index).toDouble();
      final arc = 4 * local * (1 - local);
      return 1 - peak * arc;
    }
    return 1;
  }

  /// Elastic settle: oscillates around the target with a decaying envelope.
  double _elastic(double t) {
    final decay = math.exp(-damping * t * 0.5);
    final frequency = omega * 0.6;
    return 1 - decay * math.cos(frequency * t);
  }

  static double _cosh(double x) => (math.exp(x) + math.exp(-x)) / 2;

  static double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;

  Map<String, dynamic> toJson() => {
        'stiffness': stiffness,
        'damping': damping,
        'mass': mass,
        'mode': mode.name,
        'bounces': bounces,
      };

  factory SpringCurve.fromJson(Map<String, dynamic> json) => SpringCurve(
        stiffness:
            ((json['stiffness'] as num?)?.toDouble() ?? 180).clamp(1.0, 1000.0),
        damping: ((json['damping'] as num?)?.toDouble() ?? 12).clamp(0.5, 100.0),
        mass: ((json['mass'] as num?)?.toDouble() ?? 1).clamp(0.1, 20.0),
        mode: SpringMode.fromName(json['mode'] as String?),
        bounces: ((json['bounces'] as num?)?.toInt() ?? 3).clamp(1, 8),
      );

  @override
  bool operator ==(Object other) =>
      other is SpringCurve &&
      other.stiffness == stiffness &&
      other.damping == damping &&
      other.mass == mass &&
      other.mode == mode &&
      other.bounces == bounces;

  @override
  int get hashCode => Object.hash(stiffness, damping, mass, mode, bounces);
}

enum SpringMode {
  /// Damped settle, overshooting once or twice depending on damping.
  spring,

  /// Ball-drop bounce against the target value.
  bounce,

  /// Oscillates around the target with a decaying envelope.
  elastic;

  String get label => switch (this) {
        spring => 'Spring',
        bounce => 'Bounce',
        elastic => 'Elastic',
      };

  String get description => switch (this) {
        spring => 'Overshoots once, then settles. Stiffness sets the speed.',
        bounce => 'Lands on the target and bounces, each arc smaller.',
        elastic => 'Oscillates around the target before settling.',
      };

  static SpringMode fromName(String? name) {
    for (final mode in values) {
      if (mode.name == name) return mode;
    }
    return SpringMode.spring;
  }
}

/// Either curve kind, so a keyframe holds one field rather than two nullable ones.
sealed class EasingCurve {
  const EasingCurve();

  /// Evaluates the curve at [t] in 0..1.
  double transform(double t);

  String get kind;

  Map<String, dynamic> toJson();

  static EasingCurve fromJson(Map<String, dynamic> json) =>
      switch (json['k'] as String?) {
        SpringEasing.kindName => SpringEasing(
            SpringCurve.fromJson(Map<String, dynamic>.from(json)),
          ),
        _ => BezierEasing(BezierCurve.fromJson(json)),
      };
}

class BezierEasing extends EasingCurve {
  const BezierEasing(this.curve);

  static const String kindName = 'bezier';

  final BezierCurve curve;

  @override
  String get kind => kindName;

  @override
  double transform(double t) => curve.transform(t);

  @override
  Map<String, dynamic> toJson() => {'k': kindName, ...curve.toJson()};

  @override
  bool operator ==(Object other) =>
      other is BezierEasing && other.curve == curve;

  @override
  int get hashCode => Object.hash(kindName, curve);
}

class SpringEasing extends EasingCurve {
  const SpringEasing(this.curve);

  static const String kindName = 'spring';

  final SpringCurve curve;

  @override
  String get kind => kindName;

  @override
  double transform(double t) => curve.transform(t);

  @override
  Map<String, dynamic> toJson() => {'k': kindName, ...curve.toJson()};

  @override
  bool operator ==(Object other) =>
      other is SpringEasing && other.curve == curve;

  @override
  int get hashCode => Object.hash(kindName, curve);
}

/// Named presets shown beside the curve editor.
class CurvePreset {
  const CurvePreset({
    required this.name,
    required this.curve,
    required this.group,
  });

  final String name;
  final EasingCurve curve;
  final String group;

  static const List<CurvePreset> all = [
    CurvePreset(name: 'Linear', curve: BezierEasing(BezierCurve.linear), group: 'Basic'),
    CurvePreset(name: 'Ease', curve: BezierEasing(BezierCurve.ease), group: 'Basic'),
    CurvePreset(name: 'Ease in', curve: BezierEasing(BezierCurve.easeIn), group: 'Basic'),
    CurvePreset(name: 'Ease out', curve: BezierEasing(BezierCurve.easeOut), group: 'Basic'),
    CurvePreset(
      name: 'Ease in out',
      curve: BezierEasing(BezierCurve.easeInOut),
      group: 'Basic',
    ),
    CurvePreset(name: 'Expo in', curve: BezierEasing(BezierCurve.expoIn), group: 'Sharp'),
    CurvePreset(name: 'Expo out', curve: BezierEasing(BezierCurve.expoOut), group: 'Sharp'),
    CurvePreset(name: 'Circ out', curve: BezierEasing(BezierCurve.circOut), group: 'Sharp'),
    CurvePreset(name: 'Back in', curve: BezierEasing(BezierCurve.backIn), group: 'Overshoot'),
    CurvePreset(name: 'Back out', curve: BezierEasing(BezierCurve.backOut), group: 'Overshoot'),
    CurvePreset(
      name: 'Back in out',
      curve: BezierEasing(BezierCurve.backInOut),
      group: 'Overshoot',
    ),
    CurvePreset(name: 'Gentle', curve: SpringEasing(SpringCurve.gentle), group: 'Spring'),
    CurvePreset(name: 'Snappy', curve: SpringEasing(SpringCurve.snappy), group: 'Spring'),
    CurvePreset(name: 'Wobbly', curve: SpringEasing(SpringCurve.wobbly), group: 'Spring'),
    CurvePreset(name: 'Bouncy', curve: SpringEasing(SpringCurve.bouncy), group: 'Spring'),
    CurvePreset(name: 'Elastic', curve: SpringEasing(SpringCurve.elastic), group: 'Spring'),
  ];

  static List<String> get groups {
    final seen = <String>[];
    for (final preset in all) {
      if (!seen.contains(preset.group)) seen.add(preset.group);
    }
    return seen;
  }

  static List<CurvePreset> inGroup(String group) =>
      all.where((preset) => preset.group == group).toList();
}
