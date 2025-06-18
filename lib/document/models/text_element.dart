import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';

class TextElement extends Element {
  final String text;
  final int fontSize;
  final String fontFamily;

  TextElement({
    required super.id,
    super.type = ElementType.text,
    required this.text,
    this.fontSize = 16,
    this.fontFamily = 'Arial',
    super.boundingBox = const [50, 50, 200, 50],
    super.rotation = 0,
    super.cornerRadius = 0,
    super.opacity = 1.0,
    super.fillColorHex = '#2196F3',
    super.strokeColorHex,
    super.strokeWidth = 0.0,
  });

  @override
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'text': text,
      'fontSize': fontSize,
      'fontFamily': fontFamily,
      'boundingBox': boundingBox,
      'rotation': rotation,
      'cornerRadius': cornerRadius,
      'opacity': opacity,
      'fillColorHex': fillColorHex,
      'strokeColorHex': strokeColorHex,
      'strokeWidth': strokeWidth,
    };
  }

  TextElement copyWith({
    String? text,
    int? fontSize,
    String? fontFamily,
    List<double>? boundingBox,
    double? rotation,
    double? cornerRadius,
    double? opacity,
    String? fillColorHex,
    String? strokeColorHex,
    double? strokeWidth,
  }) {
    return TextElement(
      id: id,
      text: text ?? this.text,
      fontSize: fontSize ?? this.fontSize,
      fontFamily: fontFamily ?? this.fontFamily,
      boundingBox: boundingBox ?? this.boundingBox,
      rotation: rotation ?? this.rotation,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      opacity: opacity ?? this.opacity,
      fillColorHex: fillColorHex ?? this.fillColorHex,
      strokeColorHex: strokeColorHex ?? this.strokeColorHex,
      strokeWidth: strokeWidth ?? this.strokeWidth,
    );
  }

  factory TextElement.fromJson(Map<String, dynamic> json) {
    return TextElement(
      id: json['id'],
      text: json['text'],
      fontSize: json['fontSize'] ?? 16,
      fontFamily: json['fontFamily'] ?? 'Arial',
      boundingBox: List<double>.from(json['boundingBox'] ?? [50, 50, 200, 50]),
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
      cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 0.0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      fillColorHex: json['fillColorHex'] ?? '#2196F3',
      strokeColorHex: json['strokeColorHex'],
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
