import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/geometry/geometry_ref.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/media_element.dart';
import 'package:slide/document/models/paint/effect_model.dart';
import 'package:slide/document/models/paint/fill_model.dart';
import 'package:slide/document/models/pen_element.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/smartart/smart_art_element.dart';
import 'package:slide/document/models/table/table_element.dart';
import 'package:slide/document/models/text_element.dart';

class Element {
  final String id;
  final ElementType type;
  final double rotation;
  final double cornerRadius;
  final double opacity;
  final String fillColorHex;
  final String? strokeColorHex;
  final double strokeWidth;
  final List<double> boundingBox;

  /// Optional display label used by the layers panel.
  final String? name;

  /// Rotation pivot inside the bounding box, in relative 0..1 coordinates
  /// (0.5/0.5 = center).
  final double anchorX;
  final double anchorY;

  /// Model v2: click target. An internal slide jump is stored as `slide:<id>`.
  final String? hyperlink;

  /// Model v2: shadow or glow. [NoEffect] means the painter skips its saveLayer.
  final EffectModel effect;

  /// Model v2: richer fill than [fillColorHex] can express.
  ///
  /// When non-null this wins for painting. [fillColorHex] is retained as the
  /// value the simple colour picker edits and the value exported for a solid
  /// fill, so every existing inspector control keeps working.
  final FillModel? fillOverride;

  /// Model v2: outline definition. Null means the element's own type decides.
  final GeometryRef? geometry;

  Element({
    required this.id,
    required this.type,
    this.rotation = 0,
    this.cornerRadius = 0,
    this.opacity = 1.0,
    this.fillColorHex = '#2196F3',
    this.strokeColorHex,
    this.strokeWidth = 0.0,
    this.boundingBox = const [50, 50, 200, 50],
    this.name,
    this.anchorX = 0.5,
    this.anchorY = 0.5,
    this.hyperlink,
    this.effect = const NoEffect(),
    this.fillOverride,
    this.geometry,
  });

  /// Fill actually used for painting: the override when present, otherwise the
  /// flat colour promoted to a [SolidFill].
  FillModel get effectiveFill =>
      fillOverride ?? SolidFill(colorHex: fillColorHex, alpha: 1.0);

  bool get hasHyperlink => hyperlink != null && hyperlink!.isNotEmpty;

  /// True when [hyperlink] targets another slide rather than a URL.
  bool get linksToSlide => hyperlink?.startsWith('slide:') ?? false;

  String? get linkedSlideId =>
      linksToSlide ? hyperlink!.substring('slide:'.length) : null;

  double get left => boundingBox[0];
  double get top => boundingBox[1];
  double get width => boundingBox[2];
  double get height => boundingBox[3];

  /// The v2 fields, split out so every subclass writes them identically without
  /// repeating the conditional-key logic.
  Map<String, dynamic> v2FieldsToJson() => {
        if (hyperlink != null) 'href': hyperlink,
        if (!effect.isNoop) 'fx': effect.toJson(),
        if (fillOverride != null) 'fill2': fillOverride!.toJson(),
        if (geometry != null) 'geom': geometry!.toJson(),
      };

  /// Reads the v2 fields from [json], tolerating their absence so a `sldeck-1`
  /// payload loads with defaults instead of throwing.
  static ElementV2Fields readV2Fields(Map<String, dynamic> json) =>
      ElementV2Fields(
        hyperlink: json['href'] as String?,
        effect: json['fx'] is Map
            ? EffectModel.fromJson(Map<String, dynamic>.from(json['fx'] as Map))
            : const NoEffect(),
        fillOverride: json['fill2'] is Map
            ? FillModel.fromJson(
                Map<String, dynamic>.from(json['fill2'] as Map))
            : null,
        geometry: json['geom'] is Map
            ? GeometryRef.fromJson(
                Map<String, dynamic>.from(json['geom'] as Map))
            : null,
      );

  /// Reads a bounding box, coercing integers to doubles.
  ///
  /// `List<double>.from` throws on `[10, 20, 30, 40]`, which is what any
  /// hand-written or externally produced deck contains, since JSON has no
  /// separate integer type. Coercing here keeps that from crashing the open.
  static List<double> readBoundingBox(
    Object? source, [
    List<double> fallback = const [50, 50, 200, 50],
  ]) {
    if (source is! List || source.length < 4) return List.of(fallback);
    final box = <double>[];
    for (final value in source) {
      if (value is num) {
        box.add(value.toDouble());
      } else {
        return List.of(fallback);
      }
    }
    return box;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'rotation': rotation,
      'cornerRadius': cornerRadius,
      'opacity': opacity,
      'fillColorHex': fillColorHex,
      'strokeColorHex': strokeColorHex,
      'strokeWidth': strokeWidth,
      'boundingBox': boundingBox,
      if (name != null) 'name': name,
      'anchorX': anchorX,
      'anchorY': anchorY,
      ...v2FieldsToJson(),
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
      case ElementType.video:
        return VideoElement.fromJson(json);
      case ElementType.audio:
        return AudioElement.fromJson(json);
      case ElementType.shape:
        return ShapeElement.fromJson(json);
      case ElementType.pen:
        return PenElement.fromJson(json);
      case ElementType.group:
        return GroupElement.fromJson(json);
      case ElementType.table:
        return TableElement.fromJson(json);
      case ElementType.chart:
        return ChartElement.fromJson(json);
      case ElementType.smartArt:
        return SmartArtElement.fromJson(json);
    }
  }
}

/// Carrier for the four v2 [Element] fields, so subclass `fromJson` factories
/// can read them in one call and forward them to `super`.
class ElementV2Fields {
  final String? hyperlink;
  final EffectModel effect;
  final FillModel? fillOverride;
  final GeometryRef? geometry;

  const ElementV2Fields({
    this.hyperlink,
    this.effect = const NoEffect(),
    this.fillOverride,
    this.geometry,
  });
}
