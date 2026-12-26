import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/pen_element.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/text_element.dart';

extension ElementCopyExtension on Element {
  Element copyWithBox(List<double> newBox) {
    return copyWithFields(boundingBox: newBox);
  }

  Element copyWithId(String newId) {
    return copyWithFields(id: newId);
  }

  /// Returns a copy with the supplied fields replaced.
  ///
  /// Covers every property the timeline can animate. Before, it carried only
  /// geometry and rotation, so an animated fill colour or corner radius had
  /// nowhere to land and the renderer silently drew the resting value.
  Element copyWithFields({
    String? id,
    List<double>? boundingBox,
    double? anchorX,
    double? anchorY,
    double? rotation,
    double? opacity,
    double? cornerRadius,
    String? fillColorHex,
    String? strokeColorHex,
    double? strokeWidth,
  }) {
    final Element self = this;
    final String nextId = id ?? self.id;
    final List<double> nextBox =
        boundingBox ?? List<double>.from(self.boundingBox);
    final double nextAnchorX = anchorX ?? self.anchorX;
    final double nextAnchorY = anchorY ?? self.anchorY;
    final double nextRotation = rotation ?? self.rotation;
    final double nextOpacity = opacity ?? self.opacity;
    final double nextCornerRadius = cornerRadius ?? self.cornerRadius;
    final String nextFill = fillColorHex ?? self.fillColorHex;
    final String? nextStroke = strokeColorHex ?? self.strokeColorHex;
    final double nextStrokeWidth = strokeWidth ?? self.strokeWidth;

    if (self is TextElement) {
      // Rebuilt through the run-preserving constructor rather than .plain, so
      // rich-text runs survive an animated property change.
      return TextElement(
        id: nextId,
        runs: self.runs,
        paragraphStyle: self.paragraphStyle,
        autofit: self.autofit,
        verticalAlignment: self.verticalAlignment,
        boundingBox: nextBox,
        rotation: nextRotation,
        cornerRadius: nextCornerRadius,
        opacity: nextOpacity,
        fillColorHex: nextFill,
        strokeColorHex: nextStroke,
        strokeWidth: nextStrokeWidth,
        name: self.name,
        anchorX: nextAnchorX,
        anchorY: nextAnchorY,
        hyperlink: self.hyperlink,
        effect: self.effect,
        fillOverride: self.fillOverride,
        geometry: self.geometry,
      );
    }
    if (self is ImageElement) {
      return ImageElement(
        id: nextId,
        imageUrl: self.imageUrl,
        imageSource: self.imageSource,
        crop: self.crop,
        boundingBox: nextBox,
        rotation: nextRotation,
        cornerRadius: nextCornerRadius,
        opacity: nextOpacity,
        fillColorHex: nextFill,
        strokeColorHex: nextStroke,
        strokeWidth: nextStrokeWidth,
        name: self.name,
        anchorX: nextAnchorX,
        anchorY: nextAnchorY,
        hyperlink: self.hyperlink,
        effect: self.effect,
        fillOverride: self.fillOverride,
        geometry: self.geometry,
      );
    }
    if (self is ShapeElement) {
      return ShapeElement(
        id: nextId,
        shapeType: self.shapeType,
        boundingBox: nextBox,
        rotation: nextRotation,
        cornerRadius: nextCornerRadius,
        opacity: nextOpacity,
        fillColorHex: nextFill,
        strokeColorHex: nextStroke,
        strokeWidth: nextStrokeWidth,
        name: self.name,
        anchorX: nextAnchorX,
        anchorY: nextAnchorY,
        hyperlink: self.hyperlink,
        effect: self.effect,
        fillOverride: self.fillOverride,
        geometry: self.geometry,
      );
    }
    if (self is PenElement) {
      return PenElement(
        id: nextId,
        points: List<double>.from(self.points),
        boundingBox: nextBox,
        rotation: nextRotation,
        cornerRadius: nextCornerRadius,
        opacity: nextOpacity,
        fillColorHex: nextFill,
        strokeColorHex: nextStroke,
        strokeWidth: nextStrokeWidth,
        name: self.name,
        anchorX: nextAnchorX,
        anchorY: nextAnchorY,
      );
    }
    if (self is GroupElement) {
      return GroupElement(
        id: nextId,
        elements: self.elements,
        boundingBox: nextBox,
        rotation: nextRotation,
        cornerRadius: nextCornerRadius,
        opacity: nextOpacity,
        fillColorHex: nextFill,
        strokeColorHex: nextStroke,
        strokeWidth: nextStrokeWidth,
        name: self.name,
        anchorX: nextAnchorX,
        anchorY: nextAnchorY,
        hyperlink: self.hyperlink,
        effect: self.effect,
        fillOverride: self.fillOverride,
        geometry: self.geometry,
      );
    }
    return self;
  }
}
