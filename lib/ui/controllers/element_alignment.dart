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
