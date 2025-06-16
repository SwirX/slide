import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';

class ShapeElement extends Element {
  final String shapeType;
  final List<int> boundingBox;

  ShapeElement({
    required super.id,
    required this.shapeType,
    this.boundingBox = const [0, 0, 0, 0],
  }) : super(type: ElementType.shape);

  @override
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'shapeType': shapeType,
      'boundingBox': boundingBox,
    };
  }

  factory ShapeElement.fromJson(Map<String, dynamic> json) {
    return ShapeElement(
      id: json['id'],
      shapeType: json['shapeType'],
      boundingBox: List<int>.from(json['boundingBox'] ?? [0, 0, 0, 0]),
    );
  }
}
