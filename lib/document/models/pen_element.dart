import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';

/// Freehand stroke drawn with the pen tool. Points are stored normalized to
/// the bounding box (0..1) so scaling and moving stay lossless.
class PenElement extends Element {
  final List<double> points;

  PenElement({
    required super.id,
    this.points = const [],
    super.boundingBox,
    super.rotation = 0,
    super.cornerRadius = 0,
    super.opacity = 1.0,
    super.fillColorHex = '#FFFFFF',
    super.strokeColorHex,
    super.strokeWidth = 2.0,
    super.name,
    super.anchorX = 0.5,
    super.anchorY = 0.5,
  }) : super(type: ElementType.pen);

  @override
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'points': points,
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

  factory PenElement.fromJson(Map<String, dynamic> json) {
    return PenElement(
      id: json['id'],
      points: List<double>.from(json['points'] ?? []),
      boundingBox:
          Element.readBoundingBox(json['boundingBox'], const [50, 50, 200, 150]),
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
      cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 0.0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      fillColorHex: json['fillColorHex'] ?? '#FFFFFF',
      strokeColorHex: json['strokeColorHex'],
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 2.0,
      anchorX: (json['anchorX'] as num?)?.toDouble() ?? 0.5,
      anchorY: (json['anchorY'] as num?)?.toDouble() ?? 0.5,
      name: json['name'] as String?,
    );
  }

  PenElement copyWith({
    String? id,
    List<double>? points,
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
    return PenElement(
      id: id ?? this.id,
      points: points ?? this.points,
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
}
