import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';

class TextElement extends Element {
  final String text;
  final int fontSize;
  final String fontFamily;
  final List<double> boundingBox;

  TextElement({
    required super.id,
    super.type = ElementType.text,
    required this.text,
    this.fontSize = 16,
    this.fontFamily = 'Arial',
    this.boundingBox = const [50, 50, 200, 50],
    super.rotation = 0,
    super.cornerRadius = 0,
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
    };
  }

  TextElement copyWith({
    String? text,
    int? fontSize,
    String? fontFamily,
    List<double>? boundingBox,
    double? rotation,
    double? cornerRadius,
  }) {
    return TextElement(
      id: id,
      text: text ?? this.text,
      fontSize: fontSize ?? this.fontSize,
      fontFamily: fontFamily ?? this.fontFamily,
      boundingBox: boundingBox ?? this.boundingBox,
      rotation: rotation ?? this.rotation,
      cornerRadius: cornerRadius ?? this.cornerRadius,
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
    );
  }
}
