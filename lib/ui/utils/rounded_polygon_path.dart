import 'dart:math' as math;
import 'dart:ui';

/// Builds a closed polygon path whose corners are rounded with circular
/// arcs approximated by quadratic beziers. Tangent lengths are clamped per
/// corner so acute vertices (e.g. star tips) never overshoot their edges.
Path buildRoundedPolygonPath(
  List<Offset> vertices,
  double cornerRadius,
) {
  final Path path = Path();
  final int count = vertices.length;
  if (count < 3 || cornerRadius <= 0) {
    if (vertices.isEmpty) return path;
    path.moveTo(vertices.first.dx, vertices.first.dy);
    for (int i = 1; i < count; i++) {
      path.lineTo(vertices[i].dx, vertices[i].dy);
    }
    path.close();
    return path;
  }

  bool firstCornerProcessed = false;

  for (int i = 0; i < count; i++) {
    final Offset previous = vertices[(i - 1 + count) % count];
    final Offset current = vertices[i];
    final Offset next = vertices[(i + 1) % count];

    final Offset incomingDirection = (previous - current);
    final Offset outgoingDirection = (next - current);
    final double incomingLength = incomingDirection.distance;
    final double outgoingLength = outgoingDirection.distance;
    if (incomingLength == 0 || outgoingLength == 0) continue;
    final Offset toPrevious = incomingDirection / incomingLength;
    final Offset toNext = outgoingDirection / outgoingLength;

    final double cosInteriorAngle =
        ((toPrevious.dx * toNext.dx) + (toPrevious.dy * toNext.dy))
            .clamp(-1.0, 1.0);
    final double interiorAngle = math.acos(cosInteriorAngle);

    final double tangentLength =
        cornerRadius / math.max(0.0001, math.tan(interiorAngle / 2));
    final double clampedIncoming =
        math.min(tangentLength, incomingLength * 0.5);
    final double clampedOutgoing =
        math.min(tangentLength, outgoingLength * 0.5);

    final Offset segmentStart =
        current + toPrevious * clampedIncoming;
    final Offset segmentEnd = current + toNext * clampedOutgoing;

    if (!firstCornerProcessed) {
      path.moveTo(segmentStart.dx, segmentStart.dy);
      firstCornerProcessed = true;
    } else {
      path.lineTo(segmentStart.dx, segmentStart.dy);
    }
    path.quadraticBezierTo(
      current.dx,
      current.dy,
      segmentEnd.dx,
      segmentEnd.dy,
    );
  }

  path.close();
  return path;
}

List<Offset> triangleVertices(Size size) {
  return [
    Offset(size.width / 2, 0),
    Offset(size.width, size.height),
    Offset(0, size.height),
  ];
}

List<Offset> starVertices(Size size, {int points = 5}) {
  final double cx = size.width / 2;
  final double cy = size.height / 2;
  final double outerRadius = math.min(size.width, size.height) / 2;
  final double innerRadius = outerRadius * 0.4;

  return List<Offset>.generate(points * 2, (index) {
    final double radius = index.isEven ? outerRadius : innerRadius;
    final double angle = (index * math.pi / points) - (math.pi / 2);
    return Offset(
      cx + radius * math.cos(angle),
      cy + radius * math.sin(angle),
    );
  });
}
