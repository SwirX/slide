import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';

enum ImageSource { network, file }

/// Fractional crop insets, matching OOXML `a:srcRect`.
///
/// Each value is the share of the source image removed from that edge, so
/// 0.25 left means the visible region starts a quarter of the way in.
class ImageCrop {
  final double left;
  final double top;
  final double right;
  final double bottom;

  const ImageCrop({
    this.left = 0,
    this.top = 0,
    this.right = 0,
    this.bottom = 0,
  });

  bool get isEmpty => left == 0 && top == 0 && right == 0 && bottom == 0;

  /// Visible fraction of the source width.
  double get visibleWidth => (1 - left - right).clamp(0.0, 1.0);

  /// Visible fraction of the source height.
  double get visibleHeight => (1 - top - bottom).clamp(0.0, 1.0);

  Map<String, dynamic> toJson() => {
        if (left != 0) 'l': left,
        if (top != 0) 't': top,
        if (right != 0) 'r': right,
        if (bottom != 0) 'b': bottom,
      };

  factory ImageCrop.fromJson(Map<String, dynamic> json) => ImageCrop(
        left: ((json['l'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0),
        top: ((json['t'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0),
        right: ((json['r'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0),
        bottom: ((json['b'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0),
      );

  @override
  bool operator ==(Object other) =>
      other is ImageCrop &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);
}

class ImageElement extends Element {
  final String imageUrl;
  final ImageSource imageSource;

  /// Model v2: crop insets from OOXML `a:srcRect`.
  final ImageCrop crop;

  ImageElement({
    required super.id,
    this.imageUrl = '',
    this.imageSource = ImageSource.network,
    this.crop = const ImageCrop(),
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
    super.hyperlink,
    super.effect,
    super.fillOverride,
    super.geometry,
  }) : super(type: ElementType.image);

  bool get isCropped => !crop.isEmpty;

  @override
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'imageUrl': imageUrl,
      'imageSource': imageSource.name,
      if (!crop.isEmpty) 'crop': crop.toJson(),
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
      ...v2FieldsToJson(),
    };
  }

  ImageElement copyWith({
    String? imageUrl,
    ImageSource? imageSource,
    ImageCrop? crop,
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
    String? hyperlink,
  }) {
    return ImageElement(
      id: id,
      imageUrl: imageUrl ?? this.imageUrl,
      imageSource: imageSource ?? this.imageSource,
      crop: crop ?? this.crop,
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
      hyperlink: hyperlink ?? this.hyperlink,
      effect: effect,
      fillOverride: fillOverride,
      geometry: geometry,
    );
  }

  factory ImageElement.fromJson(Map<String, dynamic> json) {
    final v2 = Element.readV2Fields(json);
    return ImageElement(
      id: json['id'],
      imageUrl: json['imageUrl'] ?? '',
      imageSource: switch (json['imageSource']) {
        'file' => ImageSource.file,
        // Legacy saves may carry a placeholder marker; an empty URL renders
        // the placeholder anyway.
        _ => ImageSource.network,
      },
      crop: json['crop'] is Map
          ? ImageCrop.fromJson(Map<String, dynamic>.from(json['crop'] as Map))
          : const ImageCrop(),
      boundingBox: Element.readBoundingBox(json['boundingBox']),
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
      cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 0.0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      fillColorHex: json['fillColorHex'] ?? '#2196F3',
      strokeColorHex: json['strokeColorHex'],
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 0.0,
      anchorX: (json['anchorX'] as num?)?.toDouble() ?? 0.5,
      anchorY: (json['anchorY'] as num?)?.toDouble() ?? 0.5,
      name: json['name'] as String?,
      hyperlink: v2.hyperlink,
      effect: v2.effect,
      fillOverride: v2.fillOverride,
      geometry: v2.geometry,
    );
  }
}
