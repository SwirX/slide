import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/media_element.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/pen_element.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/text_element.dart';

class Element {
  final String id;
  final ElementType type;
  final double rotation;
  final double cornerRadius;
  final double opacity;
  final String fillColorHex;
  final String? strokeColorHex;
  final double strokeWidth;
  final List<double> boundingBox;

  /// Optional display label used by the layers panel.
  final String? name;

  /// Rotation pivot inside the bounding box, in relative 0..1 coordinates
  /// (0.5/0.5 = center).
  final double anchorX;
  final double anchorY;

  Element({
    required this.id,
    required this.type,
    this.rotation = 0,
    this.cornerRadius = 0,
    this.opacity = 1.0,
    this.fillColorHex = '#2196F3',
    this.strokeColorHex,
    this.strokeWidth = 0.0,
    this.boundingBox = const [50, 50, 200, 50],
    this.name,
    this.anchorX = 0.5,
    this.anchorY = 0.5,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'rotation': rotation,
      'cornerRadius': cornerRadius,
      'opacity': opacity,
      'fillColorHex': fillColorHex,
      'strokeColorHex': strokeColorHex,
      'strokeWidth': strokeWidth,
      'boundingBox': boundingBox,
      if (name != null) 'name': name,
      'anchorX': anchorX,
      'anchorY': anchorY,
    };
  }

  factory Element.fromJson(Map<String, dynamic> json) {
    final rawType = json['type'];
    final typeStr = rawType is String
        ? rawType.replaceAll('ElementType.', '')
        : rawType.toString();
    final type = ElementType.values.firstWhere(
      (e) => e.name == typeStr || e.toString() == 'ElementType.$typeStr',
      orElse: () => throw Exception('Unknown element type: ${json['type']}'),
    );

    switch (type) {
      case ElementType.text:
        return TextElement.fromJson(json);
      case ElementType.image:
        return ImageElement.fromJson(json);
      case ElementType.video:
        return VideoElement.fromJson(json);
      case ElementType.audio:
        return AudioElement.fromJson(json);
      case ElementType.shape:
        return ShapeElement.fromJson(json);
      case ElementType.pen:
        return PenElement.fromJson(json);
      case ElementType.group:
        return GroupElement.fromJson(json);
    }
  }
}
