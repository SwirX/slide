import 'package:flutter/material.dart';

import 'package:slide/document/models/animation_curves.dart';

/// Interactive cubic-bezier editor: a grid, draggable control handles and a
/// dot animating along the curve for live feedback.
class BezierCurveEditor extends StatefulWidget {
  final CurveDef initial;
  const BezierCurveEditor({super.key, required this.initial});

  @override
  State<BezierCurveEditor> createState() => _BezierCurveEditorState();
}

class _BezierCurveEditorState extends State<BezierCurveEditor>
    with SingleTickerProviderStateMixin {
  late double p1x = widget.initial.p1x;
  late double p1y = widget.initial.p1y;
  late double p2x = widget.initial.p2x;
  late double p2y = widget.initial.p2y;
  late final AnimationController _preview =
      AnimationController(vsync: this, duration: const Duration(seconds: 1))
        ..repeat(reverse: true);

  static const double _size = 220;

  @override
  void dispose() {
    _preview.dispose();
    super.dispose();
  }

  CurveDef get curve => CurveDef(
      id: widget.initial.id,
      name: widget.initial.name,
      p1x: p1x,
      p1y: p1y,
      p2x: p2x,
      p2y: p2y);

  Offset _toLocal(double x, double y) =>
      Offset(x * _size, (1 - y) * _size);

  (double, double) _fromLocal(Offset l) => (
        (l.dx / _size).clamp(-0.5, 1.5).toDouble(),
        (1 - l.dy / _size).clamp(-0.5, 1.5).toDouble(),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onPanStart: (d) => _drag(d.localPosition),
          onPanUpdate: (d) => _drag(d.localPosition),
          child: CustomPaint(
            size: const Size.square(_size),
            painter: _CurvePainter(
              curve: curve,
              progress: _preview,
            ),
          ),
        ),
        Text('p1 (${p1x.toStringAsFixed(2)}, ${p1y.toStringAsFixed(2)})   '
            'p2 (${p2x.toStringAsFixed(2)}, ${p2y.toStringAsFixed(2)})',
            style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500)),
      ],
    );
  }

  void _drag(Offset local) {
    final d1 = (local - _toLocal(p1x, p1y)).distance;
    final d2 = (local - _toLocal(p2x, p2y)).distance;
    final (nx, ny) = _fromLocal(local);
    setState(() {
      if (d1 <= d2) {
        p1x = nx;
        p1y = ny;
      } else {
        p2x = nx;
        p2y = ny;
      }
    });
  }
}

class _CurvePainter extends CustomPainter {
  final CurveDef curve;
  final Animation<double> progress;

  _CurvePainter({required this.curve, required this.progress})
      : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    Offset pt(double x, double y) => Offset(x * s, (1 - y) * s);

    final grid = Paint()
      ..color = Colors.white12
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      canvas.drawLine(pt(i / 4, 0), pt(i / 4, 1), grid);
      canvas.drawLine(pt(0, i / 4), pt(1, i / 4), grid);
    }

    final handlePaint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1.2;
    final c = curve.cubic;
    final start = pt(0, 0);
    final end = pt(1, 1);
    final h1 = pt(curve.p1x, curve.p1y);
    final h2 = pt(curve.p2x, curve.p2y);
    canvas.drawLine(start, h1, handlePaint);
    canvas.drawLine(end, h2, handlePaint);
    for (final h in [h1, h2]) {
      canvas.drawCircle(h, 6, Paint()..color = Colors.blueAccent);
    }

    final path = Path()..moveTo(start.dx, start.dy);
    path.cubicTo(h1.dx, h1.dy, h2.dx, h2.dy, end.dx, end.dy);
    canvas.drawPath(
        path,
        Paint()
          ..color = Colors.blueAccent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);

    final t = progress.value;
    final eased = c.transform(t);
    canvas.drawCircle(pt(t, eased), 5, Paint()..color = Colors.amberAccent);
  }

  @override
  bool shouldRepaint(_CurvePainter old) => old.curve != curve;
}
