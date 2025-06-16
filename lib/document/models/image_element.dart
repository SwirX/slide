import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';

class ImageElement extends Element {
  final String imageUrl;
  final List<double> boundingBox;

  ImageElement({
    required super.id,
    required this.imageUrl,
    super.cornerRadius = 0,
    this.boundingBox = const [50, 50, 200, 50],
    super.rotation = 0,
  }) : super(type: ElementType.image);

  @override
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'imageUrl': imageUrl,
      'cornerRadius': cornerRadius,
      'boundingBox': boundingBox,
      'rotation': rotation,
    };
  }

  ImageElement copyWith({
    String? imageUrl,
    double? cornerRadius,
    List<double>? boundingBox,
    double? rotation,
  }) {
    return ImageElement(
      id: id,
      imageUrl: imageUrl ?? this.imageUrl,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      boundingBox: boundingBox ?? this.boundingBox,
      rotation: rotation ?? this.rotation,
    );
  }

  factory ImageElement.fromJson(Map<String, dynamic> json) {
    return ImageElement(
      id: json['id'],
      imageUrl: json['imageUrl'],
      cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 0.0,
      boundingBox: List<double>.from(json['boundingBox'] ?? [50, 50, 200, 50]),
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
