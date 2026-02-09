import 'dart:math' as math;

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

  /// Open shapes (line, arrow) keep the drag direction in the sign of the
  /// bounding box extents; these mirror the geometry so the drawn line runs
  /// from where the stroke started to where it ended.
  final bool flipX;
  final bool flipY;

  ShapePainter({
    required this.shapeType,
    required this.fillColor,
    this.strokeColor,
    this.strokeWidth = 2.0,
    this.cornerRadius = 0.0,
    this.flipX = false,
    this.flipY = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bool isOpenShape =
        shapeType.toLowerCase() == 'line' || shapeType.toLowerCase() == 'arrow';
    final Color? effectiveStroke =
        strokeColor ?? (isOpenShape ? fillColor : null);

    // Closed shapes inset their geometry by half the stroke width so the
    // outline stays fully inside the element bounds even when thick.
    final double inset =
        (!isOpenShape && effectiveStroke != null && strokeWidth > 0)
            ? strokeWidth / 2
            : 0.0;
    final Size inner = Size(
      math.max(size.width - inset * 2, 1),
      math.max(size.height - inset * 2, 1),
    );
    if (inset > 0) {
      canvas.save();
      canvas.translate(inset, inset);
    }

    final Path path = _buildGeometryPath(inner);

    if (!isOpenShape) {
      canvas.drawPath(
        path,
        Paint()
          ..color = fillColor
          ..style = PaintingStyle.fill,
      );
    }

    if (effectiveStroke != null && strokeWidth > 0) {
      canvas.drawPath(
        path,
        Paint()
          ..color = effectiveStroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
    }

    if (inset > 0) canvas.restore();
  }

  Path _buildGeometryPath(Size size) {
    switch (shapeType.toLowerCase()) {
      case 'circle':
        return Path()..addOval(Rect.fromLTWH(0, 0, size.width, size.height));
      case 'triangle':
        return buildRoundedPolygonPath(triangleVertices(size), cornerRadius);
      case 'star':
        return buildRoundedPolygonPath(starVertices(size), cornerRadius);
      case 'line':
        return _linePath(size, withHead: false);
      case 'arrow':
        return _linePath(size, withHead: true);
      default:
        return Path()..addRRect(RRect.fromRectAndRadius(
            Rect.fromLTWH(0, 0, size.width, size.height),
            Radius.circular(cornerRadius),
          ));
    }
  }

  Path _linePath(Size size, {required bool withHead}) {
    // Open shapes are always drawn horizontally across the box middle;
    // element rotation carries the drag angle instead of flips.
    final Path path = Path();
    final Offset start = Offset(0, size.height / 2);
    final Offset end = Offset(size.width, size.height / 2);
    final double span = (end - start).distance;
    if (span == 0) return path;
    final Offset direction = (end - start) / span;

    path.moveTo(start.dx, start.dy);
    path.lineTo(end.dx, end.dy);

    if (!withHead) return path;

    const double headLength = 16.0;
    const double headHalfAngle = 0.45;
    final Offset backwards = -direction;
    for (final double sign in [-1.0, 1.0]) {
      final Offset rotated = Offset(
        backwards.dx * math.cos(headHalfAngle) -
            backwards.dy * math.sin(headHalfAngle) * sign,
        backwards.dx * math.sin(headHalfAngle) * sign +
            backwards.dy * math.cos(headHalfAngle),
      );
      final Offset wing = end + rotated * headLength;
      path.moveTo(end.dx, end.dy);
      path.lineTo(wing.dx, wing.dy);
    }
    return path;
  }

  @override
  bool shouldRepaint(covariant ShapePainter oldDelegate) {
    return oldDelegate.shapeType != shapeType ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.strokeColor != strokeColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.cornerRadius != cornerRadius ||
        oldDelegate.flipX != flipX ||
        oldDelegate.flipY != flipY;
  }
}
