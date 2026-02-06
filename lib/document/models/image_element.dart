import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';

enum ImageSource { network, file }

class ImageElement extends Element {
  final String imageUrl;
  final ImageSource imageSource;

  ImageElement({
    required super.id,
    this.imageUrl = '',
    this.imageSource = ImageSource.network,
    super.boundingBox = const [50, 50, 200, 50],
    super.rotation = 0,
    super.cornerRadius = 0,
    super.opacity = 1.0,
    super.fillColorHex = '#2196F3',
    super.strokeColorHex,
    super.strokeWidth = 0.0,
    super.name,
    super.anchorX = 0.5,
    super.anchorY = 0.5,
  }) : super(type: ElementType.image);

  @override
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'imageUrl': imageUrl,
      'imageSource': imageSource.name,
      'boundingBox': boundingBox,
      'anchorX': anchorX,
      'anchorY': anchorY,
      'rotation': rotation,
      'cornerRadius': cornerRadius,
      'opacity': opacity,
      'fillColorHex': fillColorHex,
      'strokeColorHex': strokeColorHex,
      'strokeWidth': strokeWidth,
      'name': name,
    };
  }

  ImageElement copyWith({
    String? imageUrl,
    ImageSource? imageSource,
    List<double>? boundingBox,
    double? rotation,
    double? cornerRadius,
    double? opacity,
    String? fillColorHex,
    String? strokeColorHex,
    double? strokeWidth,
    double? anchorX,
    double? anchorY,
    String? name,
  }) {
    return ImageElement(
      id: id,
      imageUrl: imageUrl ?? this.imageUrl,
      imageSource: imageSource ?? this.imageSource,
      boundingBox: boundingBox ?? this.boundingBox,
      rotation: rotation ?? this.rotation,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      opacity: opacity ?? this.opacity,
      fillColorHex: fillColorHex ?? this.fillColorHex,
      strokeColorHex: strokeColorHex ?? this.strokeColorHex,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      anchorX: anchorX ?? this.anchorX,
      anchorY: anchorY ?? this.anchorY,
      name: name ?? this.name,
    );
  }

  factory ImageElement.fromJson(Map<String, dynamic> json) {
    return ImageElement(
      id: json['id'],
      imageUrl: json['imageUrl'] ?? '',
      imageSource: switch (json['imageSource']) {
        'file' => ImageSource.file,
        // Legacy saves may carry a placeholder marker; an empty URL renders
        // the placeholder anyway.
        _ => ImageSource.network,
      },
      boundingBox: List<double>.from(json['boundingBox'] ?? [50, 50, 200, 50]),
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
      cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 0.0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      fillColorHex: json['fillColorHex'] ?? '#2196F3',
      strokeColorHex: json['strokeColorHex'],
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 0.0,
      anchorX: (json['anchorX'] as num?)?.toDouble() ?? 0.5,
      anchorY: (json['anchorY'] as num?)?.toDouble() ?? 0.5,
      name: json['name'] as String?,
    );
  }
}
