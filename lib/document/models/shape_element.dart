import 'dart:math' as math;

import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/geometry/geometry_ref.dart';
import 'package:slide/document/models/paint/effect_model.dart';
import 'package:slide/document/models/paint/fill_model.dart';

class ShapeElement extends Element {
  /// Converts legacy signed open-shape boxes (extents carried the drag
  /// direction, drawn corner to corner) into the current canonical form:
  /// a horizontal strip centered on the segment midpoint with the drag
  /// angle stored separately as rotation. Returns `(box, rotationDeg)`.
  static (List<double>, double) sanitizeOpenBox(
      String shapeType, List<double> box, double rotation) {
    final t = shapeType.toLowerCase();
    if (t != 'line' && t != 'arrow') return (box, rotation);
    final x = box[0], y = box[1], w = box[2], h = box[3];
    // Already canonical: positive width and no more than strip thickness.
    if (w >= 0 && h.abs() <= 4.001) return (box, rotation);
    final length = math.sqrt(w * w + h * h);
    final cx = x + w / 2;
    final cy = y + h / 2;
    if (length < 0.001) return ([cx - 0.5, cy - 1, 1.0, 2.0], 0.0);
    final angle = math.atan2(h, w) * 180 / math.pi;
    return ([cx - length / 2, cy - 1, length, 2.0], angle);
  }

  final String shapeType;

  ShapeElement({
    required super.id,
    required this.shapeType,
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
  }) : super(type: ElementType.shape);

  @override
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'shapeType': shapeType,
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

  ShapeElement copyWith({
    String? shapeType,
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
    EffectModel? effect,
    FillModel? fillOverride,
    GeometryRef? geometry,
  }) {
    return ShapeElement(
      id: id,
      shapeType: shapeType ?? this.shapeType,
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
      effect: effect ?? this.effect,
      fillOverride: fillOverride ?? this.fillOverride,
      geometry: geometry ?? this.geometry,
    );
  }

  factory ShapeElement.fromJson(Map<String, dynamic> json) {
    final v2 = Element.readV2Fields(json);
    return ShapeElement(
      id: json['id'],
      shapeType: json['shapeType'],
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
