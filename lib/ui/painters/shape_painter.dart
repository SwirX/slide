import 'package:flutter/rendering.dart';
import 'package:slide/ui/utils/rounded_polygon_path.dart';

/// Paints vector shapes. Corner rounding is applied to the geometry itself
/// (triangle tips, star points, rectangle corners); circles are unaffected
/// since their outline has no corners.
class ShapePainter extends CustomPainter {
  final String shapeType;
  final Color fillColor;
  final Color? strokeColor;
  final double strokeWidth;
  final double cornerRadius;

  ShapePainter({
    required this.shapeType,
    required this.fillColor,
    this.strokeColor,
    this.strokeWidth = 2.0,
    this.cornerRadius = 0.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;

    final Path path = _buildGeometryPath(size);

    canvas.drawPath(path, fillPaint);

    if (strokeColor != null && strokeWidth > 0) {
      final Paint strokePaint = Paint()
        ..color = strokeColor!
        ..strokeWidth = strokeWidth
        ..style = PaintingStyle.stroke;
      canvas.drawPath(path, strokePaint);
    }
  }

  Path _buildGeometryPath(Size size) {
    switch (shapeType.toLowerCase()) {
      case 'circle':
        return Path()..addOval(Rect.fromLTWH(0, 0, size.width, size.height));
      case 'triangle':
        return buildRoundedPolygonPath(triangleVertices(size), cornerRadius);
      case 'star':
        return buildRoundedPolygonPath(starVertices(size), cornerRadius);
      default:
        return Path()..addRRect(RRect.fromRectAndRadius(
            Rect.fromLTWH(0, 0, size.width, size.height),
            Radius.circular(cornerRadius),
          ));
    }
  }

  @override
  bool shouldRepaint(covariant ShapePainter oldDelegate) {
    return oldDelegate.shapeType != shapeType ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.strokeColor != strokeColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.cornerRadius != cornerRadius;
  }
}
