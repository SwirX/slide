import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/element_copy.dart';

enum AlignMode { alignLeft, alignCenterH, alignRight, alignTop, alignCenterV, alignBottom }

/// Aligns element bounding boxes relative to the combined bounds of the
/// given selection, Figma-style. Mutates copies via each element's own
/// copyWith so the caller can persist them.
List<Element> computeAlignedElements(List<Element> elements, AlignMode mode) {
  if (elements.length < 2) return elements;

  double minX = double.infinity;
  double minY = double.infinity;
  double maxX = double.negativeInfinity;
  double maxY = double.negativeInfinity;
  for (final Element element in elements) {
    final List<double> box = element.boundingBox;
    minX = minX > box[0] ? box[0] : minX;
    minY = minY > box[1] ? box[1] : minY;
    maxX = maxX < box[0] + box[2] ? box[0] + box[2] : maxX;
    maxY = maxY < box[1] + box[3] ? box[1] + box[3] : maxY;
  }

  return elements.map((Element element) {
    final List<double> box = element.boundingBox;
    late final List<double> newBox;
    switch (mode) {
      case AlignMode.alignLeft:
        newBox = [minX, box[1], box[2], box[3]];
      case AlignMode.alignCenterH:
        newBox = [minX + ((maxX - minX) - box[2]) / 2, box[1], box[2], box[3]];
      case AlignMode.alignRight:
        newBox = [maxX - box[2], box[1], box[2], box[3]];
      case AlignMode.alignTop:
        newBox = [box[0], minY, box[2], box[3]];
      case AlignMode.alignCenterV:
        newBox = [box[0], minY + ((maxY - minY) - box[3]) / 2, box[2], box[3]];
      case AlignMode.alignBottom:
        newBox = [box[0], maxY - box[3], box[2], box[3]];
    }
    return element.copyWithBox(newBox);
  }).toList();
}


/// An equal-spacing suggestion: the dragged box can shift by [offset] so the
/// gaps to its flanking neighbours become exactly equal. [gap] is that shared
/// distance and [hintRect] is the stage-space rectangle the badge occupies,
/// spanning the two facing edges on the snapped axis.
class SpacingSnap {
  final double offset;
  final double gap;
  final bool vertical;
  final List<double> hintRect;

  const SpacingSnap({
    required this.offset,
    required this.gap,
    required this.vertical,
    required this.hintRect,
  });
}

/// Detects an equal-spacing opportunity for a dragged box among [others]
/// (the slide's static elements). Horizontal pass compares the gap to the
/// closest neighbour on the left with the gap to the closest one on the
/// right; when they agree within [threshold] the returned offset shifts the
/// box so both gaps become identical. Returns null when a side has no
/// neighbour or the gaps disagree beyond the threshold.
SpacingSnap? computeHorizontalSpacing(
  List<double> movingBox,
  List<Element> others, {
  double threshold = 6,
}) {
  if (movingBox.length < 4) return null;
  final double ml = movingBox[0];
  final double mr = ml + movingBox[2];

  Element? leftNeighbour;
  double leftEdge = double.negativeInfinity;
  Element? rightNeighbour;
  double rightEdge = double.infinity;
  for (final e in others) {
    if (e.boundingBox.length < 4) continue;
    final double l = e.boundingBox[0];
    final double r = l + e.boundingBox[2];
    // Vertically overlapping boxes only — a card in another row is not a
    // horizontal spacing neighbour.
    final bool overlapsV =
        movingBox[1] < e.boundingBox[1] + e.boundingBox[3] &&
            movingBox[1] + movingBox[3] > e.boundingBox[1];
    if (!overlapsV) continue;
    if (r <= ml + threshold && r > leftEdge) {
      leftEdge = r;
      leftNeighbour = e;
    }
    if (l >= mr - threshold && l < rightEdge) {
      rightEdge = l;
      rightNeighbour = e;
    }
  }
  if (leftNeighbour == null ||
      rightNeighbour == null ||
      identical(leftNeighbour, rightNeighbour)) {
    return null;
  }

  final gapL = ml - leftEdge;
  final gapR = rightEdge - mr;
  if ((gapL + gapR).abs() < 4) return null; // no room for a meaningful badge
  if ((gapL - gapR).abs() > threshold) return null;

  final offset = (gapR - gapL) / 2;
  final sharedGap = gapL + offset;
  final double cy = movingBox[1] + movingBox[3] / 2;
  return SpacingSnap(
    offset: offset,
    gap: sharedGap,
    vertical: false,
    hintRect: [leftEdge, cy - 9, rightEdge - leftEdge, 18],
  );
}

/// Vertical twin of [computeHorizontalSpacing]: compares the gap below the
/// moving box with the gap above it against vertically-overlapping boxes.
SpacingSnap? computeVerticalSpacing(
  List<double> movingBox,
  List<Element> others, {
  double threshold = 6,
}) {
  if (movingBox.length < 4) return null;
  final double mt = movingBox[1];
  final double mb = mt + movingBox[3];

  Element? topNeighbour;
  double topEdge = double.negativeInfinity;
  Element? bottomNeighbour;
  double bottomEdge = double.infinity;
  for (final e in others) {
    if (e.boundingBox.length < 4) continue;
    final double t = e.boundingBox[1];
    final double b = t + e.boundingBox[3];
    final bool overlapsH =
        movingBox[0] < e.boundingBox[0] + e.boundingBox[2] &&
            movingBox[0] + movingBox[2] > e.boundingBox[0];
    if (!overlapsH) continue;
    if (b <= mt + threshold && b > topEdge) {
      topEdge = b;
      topNeighbour = e;
    }
    if (t >= mb - threshold && t < bottomEdge) {
      bottomEdge = t;
      bottomNeighbour = e;
    }
  }
  if (topNeighbour == null ||
      bottomNeighbour == null ||
      identical(topNeighbour, bottomNeighbour)) {
    return null;
  }

  final gapT = mt - topEdge;
  final gapB = bottomEdge - mb;
  if ((gapT + gapB).abs() < 4) return null;
  if ((gapT - gapB).abs() > threshold) return null;

  final offset = (gapB - gapT) / 2;
  final sharedGap = gapT + offset;
  final double cx = movingBox[0] + movingBox[2] / 2;
  return SpacingSnap(
    offset: offset,
    gap: sharedGap,
    vertical: true,
    hintRect: [cx - 24, topEdge, 48, bottomEdge - topEdge],
  );
}
