import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';

class GroupElement extends Element {
  final List<Element> elements;

  GroupElement({
    required super.id,
    required this.elements,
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
  }) : super(type: ElementType.group);

  @override
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'elements': elements.map((e) => e.toJson()).toList(),
      'boundingBox': boundingBox,
      'rotation': rotation,
      'cornerRadius': cornerRadius,
      'opacity': opacity,
      'fillColorHex': fillColorHex,
      'strokeColorHex': strokeColorHex,
      'strokeWidth': strokeWidth,
      'name': name,
      'anchorX': anchorX,
      'anchorY': anchorY,
      ...v2FieldsToJson(),
    };
  }

  GroupElement copyWith({
    List<Element>? elements,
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
    return GroupElement(
      id: id,
      elements: elements ?? this.elements,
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

  factory GroupElement.fromJson(Map<String, dynamic> json) {
    final v2 = Element.readV2Fields(json);
    return GroupElement(
      id: json['id'],
      elements: (json['elements'] as List<dynamic>)
          .map((e) => Element.fromJson(e as Map<String, dynamic>))
          .toList(),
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

  factory GroupElement.fromElements({
    required String id,
    required List<Element> elements,
    double rotation = 0.0,
    double cornerRadius = 0.0,
  }) {
    // boundingBox is immutable on Element, so bounds are computed up front
    // and handed to the constructor instead of patched after the fact.
    return GroupElement(
      id: id,
      elements: elements,
      boundingBox: _computeBoundingBox(elements),
      rotation: rotation,
      cornerRadius: cornerRadius,
    );
  }

  /// Union of every child box, clamped to sane minimums.
  static List<double> _computeBoundingBox(List<Element> elements) {
    if (elements.isEmpty) return [50, 50, 200, 50];

    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity;

    for (final element in elements) {
      final box = element.boundingBox;
      if (box.length >= 4) {
        final x = box[0];
        final y = box[1];
        final w = box[2];
        final h = box[3];

        if (x < minX) minX = x;
        if (y < minY) minY = y;
        if (x + w > maxX) maxX = x + w;
        if (y + h > maxY) maxY = y + h;
      }
    }

    final double groupW = (maxX - minX).clamp(10.0, 10000.0);
    final double groupH = (maxY - minY).clamp(10.0, 10000.0);
    return [minX, minY, groupW, groupH];
  }

  /// Returns a copy of this group with its box recomputed around `elements`.
  GroupElement withRecalculatedBounds() =>
      copyWith(boundingBox: _computeBoundingBox(elements));
}
