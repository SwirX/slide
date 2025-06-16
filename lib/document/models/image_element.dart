import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';

class ImageElement extends Element {
  final String imageUrl;
  final int cornerRadius;
  final List<double> boundingBox;

  ImageElement({
    required super.id,
    required this.imageUrl,
    this.cornerRadius = 0,
    this.boundingBox = const [50, 50, 200, 50],
  }) : super(type: ElementType.image);

  @override
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'imageUrl': imageUrl,
      'cornerRadius': cornerRadius,
      'boundingBox': boundingBox,
    };
  }

  ImageElement copyWith({
    String? imageUrl,
    int? cornerRadius,
    List<double>? boundingBox,
  }) {
    return ImageElement(
      id: id,
      imageUrl: imageUrl ?? this.imageUrl,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      boundingBox: boundingBox ?? this.boundingBox,
    );
  }

  factory ImageElement.fromJson(Map<String, dynamic> json) {
    return ImageElement(
      id: json['id'],
      imageUrl: json['imageUrl'],
      cornerRadius: json['cornerRadius'] ?? 0,
      boundingBox: List<double>.from(json['boundingBox'] ?? [50, 50, 200, 50]),
    );
  }
}
