import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';

class TextElement extends Element {
  final String text;
  final int fontSize;
  final String fontFamily;
  final int fontWeightValue;
  final bool isItalic;
  final bool isUnderline;
  final bool isStrikethrough;
  final String horizontalAlignment;
  final String verticalAlignment;

  TextElement({
    required super.id,
    super.type = ElementType.text,
    required this.text,
    this.fontSize = 16,
    this.fontFamily = 'Inter',
    this.fontWeightValue = 400,
    this.isItalic = false,
    this.isUnderline = false,
    this.isStrikethrough = false,
    this.horizontalAlignment = 'left',
    this.verticalAlignment = 'top',
    super.boundingBox = const [50, 50, 200, 50],
    super.rotation = 0,
    super.cornerRadius = 0,
    super.opacity = 1.0,
    super.fillColorHex = '#FFFFFF',
    super.strokeColorHex,
    super.strokeWidth = 0.0,
    super.name,
    super.anchorX = 0.5,
    super.anchorY = 0.5,
  });

  Map<String, dynamic> typographyToJson() {
    return {
      'fontWeightValue': fontWeightValue,
      'isItalic': isItalic,
      'isUnderline': isUnderline,
      'isStrikethrough': isStrikethrough,
      'horizontalAlignment': horizontalAlignment,
      'verticalAlignment': verticalAlignment,
    };
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'text': text,
      'fontSize': fontSize,
      'fontFamily': fontFamily,
      ...typographyToJson(),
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

  TextElement copyWith({
    String? text,
    int? fontSize,
    String? fontFamily,
    int? fontWeightValue,
    bool? isItalic,
    bool? isUnderline,
    bool? isStrikethrough,
    String? horizontalAlignment,
    String? verticalAlignment,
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
    return TextElement(
      id: id,
      text: text ?? this.text,
      fontSize: fontSize ?? this.fontSize,
      fontFamily: fontFamily ?? this.fontFamily,
      fontWeightValue: fontWeightValue ?? this.fontWeightValue,
      isItalic: isItalic ?? this.isItalic,
      isUnderline: isUnderline ?? this.isUnderline,
      isStrikethrough: isStrikethrough ?? this.isStrikethrough,
      horizontalAlignment: horizontalAlignment ?? this.horizontalAlignment,
      verticalAlignment: verticalAlignment ?? this.verticalAlignment,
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

  factory TextElement.fromJson(Map<String, dynamic> json) {
    return TextElement(
      id: json['id'],
      text: json['text'] ?? '',
      fontSize: json['fontSize'] ?? 16,
      fontFamily: json['fontFamily'] ?? 'Inter',
      fontWeightValue: json['fontWeightValue'] ?? 400,
      isItalic: json['isItalic'] ?? false,
      isUnderline: json['isUnderline'] ?? false,
      isStrikethrough: json['isStrikethrough'] ?? false,
      horizontalAlignment: json['horizontalAlignment'] ?? 'left',
      verticalAlignment: json['verticalAlignment'] ?? 'top',
      boundingBox: List<double>.from(json['boundingBox'] ?? [50, 50, 200, 50]),
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
      cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 0.0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      fillColorHex: json['fillColorHex'] ?? '#FFFFFF',
      strokeColorHex: json['strokeColorHex'],
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 0.0,
      anchorX: (json['anchorX'] as num?)?.toDouble() ?? 0.5,
      anchorY: (json['anchorY'] as num?)?.toDouble() ?? 0.5,
      name: json['name'] as String?,
    );
  }
}
