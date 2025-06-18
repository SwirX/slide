import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';

class ImageElement extends Element {
  final String imageUrl;

  ImageElement({
    required super.id,
    required this.imageUrl,
    super.cornerRadius = 0,
    super.boundingBox = const [50, 50, 200, 50],
    super.rotation = 0,
    super.opacity = 1.0,
    super.fillColorHex = '#2196F3',
    super.strokeColorHex,
    super.strokeWidth = 0.0,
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
      'opacity': opacity,
      'fillColorHex': fillColorHex,
      'strokeColorHex': strokeColorHex,
      'strokeWidth': strokeWidth,
    };
  }

  ImageElement copyWith({
    String? imageUrl,
    double? cornerRadius,
    List<double>? boundingBox,
    double? rotation,
    double? opacity,
    String? fillColorHex,
    String? strokeColorHex,
    double? strokeWidth,
  }) {
    return ImageElement(
      id: id,
      imageUrl: imageUrl ?? this.imageUrl,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      boundingBox: boundingBox ?? this.boundingBox,
      rotation: rotation ?? this.rotation,
      opacity: opacity ?? this.opacity,
      fillColorHex: fillColorHex ?? this.fillColorHex,
      strokeColorHex: strokeColorHex ?? this.strokeColorHex,
      strokeWidth: strokeWidth ?? this.strokeWidth,
    );
  }

  factory ImageElement.fromJson(Map<String, dynamic> json) {
    return ImageElement(
      id: json['id'],
      imageUrl: json['imageUrl'],
      cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 0.0,
      boundingBox: List<double>.from(json['boundingBox'] ?? [50, 50, 200, 50]),
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      fillColorHex: json['fillColorHex'] ?? '#2196F3',
      strokeColorHex: json['strokeColorHex'],
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
