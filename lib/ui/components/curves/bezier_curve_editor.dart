import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:slide/document/models/easing/easing_curve.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/theme/design_v2.dart';

/// Draggable bezier curve editor.
///
/// Two control knobs on a normalised grid, the way After Effects and Alight
/// Motion present it. The plot area is padded so a control point pulled past the
/// 0..1 band stays visible and grabbable rather than clipping at the edge.
class BezierCurveEditor extends StatefulWidget {
  const BezierCurveEditor({
    super.key,
    required this.curve,
    required this.onChanged,
    this.size = 220,
  });

  final BezierCurve curve;
  final ValueChanged<BezierCurve> onChanged;
  final double size;

  @override
  State<BezierCurveEditor> createState() => _BezierCurveEditorState();
}

class _BezierCurveEditorState extends State<BezierCurveEditor> {
  /// Room above and below the unit square for overshoot, as a fraction of the
  /// plot height. Back-out easing reaches about 1.56, so 0.6 covers the presets
  /// with margin.
  static const double _overshootHeadroom = 0.6;

  /// Which knob a drag is moving, so a fast drag cannot jump to the other one.
  int? _activeKnob;

  /// Knob hit radius. Larger than the painted dot because a 6px target is
  /// unusable with a trackpad.
  static const double _knobHitRadius = 18;

  Rect _plotRect(Size size) => Rect.fromLTWH(0, 0, size.width, size.height);

  /// Maps curve space (x 0..1, y 0..1 with headroom) to plot pixels.
  Offset _toPixels(double x, double y, Size size) {
    final usableHeight = size.height / (1 + 2 * _overshootHeadroom);
    final top = usableHeight * _overshootHeadroom;
    return Offset(x * size.width, top + (1 - y) * usableHeight);
  }

  /// Inverse of [_toPixels].
  Offset _toCurve(Offset pixels, Size size) {
    final usableHeight = size.height / (1 + 2 * _overshootHeadroom);
    final top = usableHeight * _overshootHeadroom;
    return Offset(
      (pixels.dx / size.width).clamp(0.0, 1.0),
      1 - (pixels.dy - top) / usableHeight,
    );
  }

  void _onPanStart(DragStartDetails details, Size size) {
    final first = _toPixels(widget.curve.x1, widget.curve.y1, size);
    final second = _toPixels(widget.curve.x2, widget.curve.y2, size);
    final position = details.localPosition;

    final toFirst = (position - first).distance;
    final toSecond = (position - second).distance;

    if (toFirst > _knobHitRadius && toSecond > _knobHitRadius) {
      _activeKnob = null;
      return;
    }
    setState(() => _activeKnob = toFirst <= toSecond ? 1 : 2);
  }

  void _onPanUpdate(DragUpdateDetails details, Size size) {
    if (_activeKnob == null) return;
    final point = _toCurve(details.localPosition, size);

    // Shift snaps to a 20-step grid, which is how a precise value gets entered
    // without a numeric field.
    final snap = HardwareKeyboard.instance.isShiftPressed;
    final x = snap ? (point.dx * 20).round() / 20 : point.dx;
    final y = snap ? (point.dy * 20).round() / 20 : point.dy;

    widget.onChanged(
      _activeKnob == 1
          ? widget.curve.withFirstControl(x, y)
          : widget.curve.withSecondControl(x, y),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (details) => _onPanStart(details, size),
            onPanUpdate: (details) => _onPanUpdate(details, size),
            onPanEnd: (_) => setState(() => _activeKnob = null),
            onPanCancel: () => setState(() => _activeKnob = null),
            child: MouseRegion(
              cursor: SystemMouseCursors.precise,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Ds2.sunken,
                  borderRadius: BorderRadius.circular(Ds.rLg + 2),
                  border: Border.all(color: Ds.hairline),
                ),
                child: CustomPaint(
                  painter: _BezierPainter(
                    curve: widget.curve,
                    activeKnob: _activeKnob,
                    headroom: _overshootHeadroom,
                    plotRect: _plotRect(size),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BezierPainter extends CustomPainter {
  const _BezierPainter({
    required this.curve,
    required this.activeKnob,
    required this.headroom,
    required this.plotRect,
  });

  final BezierCurve curve;
  final int? activeKnob;
  final double headroom;
  final Rect plotRect;

  Offset _toPixels(double x, double y, Size size) {
    final usableHeight = size.height / (1 + 2 * headroom);
    final top = usableHeight * headroom;
    return Offset(x * size.width, top + (1 - y) * usableHeight);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final usableHeight = size.height / (1 + 2 * headroom);
    final top = usableHeight * headroom;

    _paintGrid(canvas, size, top, usableHeight);
    _paintUnitBand(canvas, size, top, usableHeight);
    _paintCurve(canvas, size);
    _paintHandles(canvas, size);
  }

  void _paintGrid(Canvas canvas, Size size, double top, double usableHeight) {
    final paint = Paint()
      ..color = Ds.hairline.withValues(alpha: 0.5)
      ..strokeWidth = 1;

    for (var step = 1; step < 4; step++) {
      final x = size.width * step / 4;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      final y = top + usableHeight * step / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  /// The 0..1 band, so overshoot outside it is visually obvious.
  void _paintUnitBand(
    Canvas canvas,
    Size size,
    double top,
    double usableHeight,
  ) {
    final band = Rect.fromLTWH(0, top, size.width, usableHeight);
    canvas.drawRect(
      band,
      Paint()
        ..color = Ds.hairline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    // Diagonal reference: what linear timing would look like.
    canvas.drawLine(
      Offset(0, top + usableHeight),
      Offset(size.width, top),
      Paint()
        ..color = Ds.textTertiary.withValues(alpha: 0.28)
        ..strokeWidth = 1,
    );
  }

  void _paintCurve(Canvas canvas, Size size) {
    final start = _toPixels(0, 0, size);
    final end = _toPixels(1, 1, size);
    final firstControl = _toPixels(curve.x1, curve.y1, size);
    final secondControl = _toPixels(curve.x2, curve.y2, size);

    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        firstControl.dx,
        firstControl.dy,
        secondControl.dx,
        secondControl.dy,
        end.dx,
        end.dy,
      );

    canvas.drawPath(
      path,
      Paint()
        ..color = Ds.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  void _paintHandles(Canvas canvas, Size size) {
    final start = _toPixels(0, 0, size);
    final end = _toPixels(1, 1, size);
    final firstControl = _toPixels(curve.x1, curve.y1, size);
    final secondControl = _toPixels(curve.x2, curve.y2, size);

    final leash = Paint()
      ..color = Ds.textTertiary.withValues(alpha: 0.55)
      ..strokeWidth = 1.2;
    canvas.drawLine(start, firstControl, leash);
    canvas.drawLine(end, secondControl, leash);

    _paintAnchor(canvas, start);
    _paintAnchor(canvas, end);
    _paintKnob(canvas, firstControl, active: activeKnob == 1);
    _paintKnob(canvas, secondControl, active: activeKnob == 2);
  }

  void _paintAnchor(Canvas canvas, Offset centre) {
    canvas.drawCircle(
      centre,
      3.5,
      Paint()..color = Ds.textTertiary,
    );
  }

  void _paintKnob(Canvas canvas, Offset centre, {required bool active}) {
    // A halo while dragging, so the knob stays visible under the cursor.
    if (active) {
      canvas.drawCircle(
        centre,
        13,
        Paint()..color = Ds.accent.withValues(alpha: 0.18),
      );
    }
    canvas.drawCircle(centre, active ? 7.5 : 6.5, Paint()..color = Ds.accent);
    canvas.drawCircle(
      centre,
      active ? 3.2 : 2.6,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_BezierPainter oldDelegate) =>
      oldDelegate.curve != curve || oldDelegate.activeKnob != activeKnob;
}

/// Read-only plot of any easing curve, for preset chips and keyframe rows.
///
/// Samples the curve rather than drawing a bezier path, because a spring cannot
/// be expressed as one and both kinds must render through the same widget.
class CurveThumbnail extends StatelessWidget {
  const CurveThumbnail({
    super.key,
    required this.curve,
    this.size = 34,
    this.selected = false,
  });

  final EasingCurve curve;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CurveThumbnailPainter(curve: curve, selected: selected),
      ),
    );
  }
}

class _CurveThumbnailPainter extends CustomPainter {
  const _CurveThumbnailPainter({required this.curve, required this.selected});

  final EasingCurve curve;
  final bool selected;

  /// Sample count. Enough to render a three-bounce curve without visible
  /// faceting, cheap enough for a grid of preset chips.
  static const int samples = 48;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 4.0;
    final plot = Rect.fromLTRB(
      inset,
      inset,
      size.width - inset,
      size.height - inset,
    );

    // Sample first so the vertical range can be fitted: a bounce curve
    // overshoots, and a fixed 0..1 mapping would clip its arcs.
    final values = <double>[
      for (var index = 0; index <= samples; index++)
        curve.transform(index / samples),
    ];

    var minValue = 0.0;
    var maxValue = 1.0;
    for (final value in values) {
      if (value < minValue) minValue = value;
      if (value > maxValue) maxValue = value;
    }
    final range = math.max(maxValue - minValue, 0.001);

    final path = Path();
    for (var index = 0; index < values.length; index++) {
      final t = index / samples;
      final normalised = (values[index] - minValue) / range;
      final point = Offset(
        plot.left + t * plot.width,
        plot.bottom - normalised * plot.height,
      );
      if (index == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = selected ? Ds.accent : Ds.textSecondary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CurveThumbnailPainter oldDelegate) =>
      oldDelegate.curve != curve || oldDelegate.selected != selected;
}
