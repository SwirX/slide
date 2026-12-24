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

  Element copyWithFields({
      String? id,
      List<double>? boundingBox,
      double? anchorX,
      double? anchorY,
      double? rotation,
    }) {
    final Element self = this;
    final String nextId = id ?? self.id;
    final List<double> nextBox =
        boundingBox ?? List<double>.from(self.boundingBox);
    final double nextAnchorX = anchorX ?? self.anchorX;
    final double nextAnchorY = anchorY ?? self.anchorY;
    final double nextRotation = rotation ?? self.rotation;

    if (self is TextElement) {
      return TextElement.plain(
        id: nextId,
        text: self.text,
        fontSize: self.fontSize,
        fontFamily: self.fontFamily,
        fontWeightValue: self.fontWeightValue,
        isItalic: self.isItalic,
        isUnderline: self.isUnderline,
        isStrikethrough: self.isStrikethrough,
        horizontalAlignment: self.horizontalAlignment,
        verticalAlignment: self.verticalAlignment,
        boundingBox: nextBox,
        rotation: nextRotation,
        cornerRadius: self.cornerRadius,
        opacity: self.opacity,
        fillColorHex: self.fillColorHex,
        strokeColorHex: self.strokeColorHex,
        strokeWidth: self.strokeWidth,
        anchorX: nextAnchorX,
        anchorY: nextAnchorY,
      );
    }
    if (self is ImageElement) {
      return ImageElement(
        id: nextId,
        imageUrl: self.imageUrl,
        imageSource: self.imageSource,
        boundingBox: nextBox,
        rotation: nextRotation,
        cornerRadius: self.cornerRadius,
        opacity: self.opacity,
        fillColorHex: self.fillColorHex,
        strokeColorHex: self.strokeColorHex,
        strokeWidth: self.strokeWidth,
        anchorX: nextAnchorX,
        anchorY: nextAnchorY,
      );
    }
    if (self is ShapeElement) {
      return ShapeElement(
        id: nextId,
        shapeType: self.shapeType,
        boundingBox: nextBox,
        rotation: nextRotation,
        cornerRadius: self.cornerRadius,
        opacity: self.opacity,
        fillColorHex: self.fillColorHex,
        strokeColorHex: self.strokeColorHex,
        strokeWidth: self.strokeWidth,
        anchorX: nextAnchorX,
        anchorY: nextAnchorY,
      );
    }
    if (self is PenElement) {
      return PenElement(
        id: nextId,
        points: List<double>.from(self.points),
        boundingBox: nextBox,
        rotation: nextRotation,
        cornerRadius: self.cornerRadius,
        opacity: self.opacity,
        fillColorHex: self.fillColorHex,
        strokeColorHex: self.strokeColorHex,
        strokeWidth: self.strokeWidth,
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
        cornerRadius: self.cornerRadius,
        opacity: self.opacity,
        fillColorHex: self.fillColorHex,
        strokeColorHex: self.strokeColorHex,
        strokeWidth: self.strokeWidth,
        anchorX: nextAnchorX,
        anchorY: nextAnchorY,
      );
    }
    return self;
  }
}
