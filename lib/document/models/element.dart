import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/text_element.dart';

class Element {
  final String id;
  final ElementType type;
  final double rotation;
  final double cornerRadius;

  Element({
    required this.id,
    required this.type,
    this.rotation = 0,
    this.cornerRadius = 0,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'rotation': rotation,
      'cornerRadius': cornerRadius,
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
      case ElementType.shape:
        return ShapeElement.fromJson(json);
      default:
        throw Exception('Unsupported element type: $type');
    }
  }
}
