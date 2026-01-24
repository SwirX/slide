import 'package:flutter/rendering.dart';
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/pen_element.dart';

/// Renders a freehand stroke from normalized points inside the element box.
class PenPainter extends CustomPainter {
  final List<double> points;
  final Color color;
  final double strokeWidth;

  PenPainter({
    required this.points,
    required this.color,
    required this.strokeWidth,
  });

  factory PenPainter.forElement(PenElement element) {
    return PenPainter(
      points: element.points,
      color: element.strokeColorHex != null
          ? parseHexColor(element.strokeColorHex!)
          : parseHexColor(element.fillColorHex),
      strokeWidth: element.strokeWidth,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 4 || size.isEmpty) return;
    final path = Path();
    for (var i = 0; i + 1 < points.length; i += 2) {
      final point = Offset(points[i] * size.width, points[i + 1] * size.height);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = strokeWidth,
    );
  }

  @override
  bool shouldRepaint(covariant PenPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth;
}
