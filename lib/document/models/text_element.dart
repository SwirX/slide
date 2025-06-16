import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';

class TextElement extends Element {
  final String text;
  final int fontSize;
  final String fontFamily;
  final List<int> boundingBox;

  TextElement({
    required super.id,
    super.type = ElementType.text,
    required this.text,
    this.fontSize = 16,
    this.fontFamily = 'Arial',
    this.boundingBox = const [0, 0, 0, 0],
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
    };
  }

  TextElement copyWith({
    String? text,
    int? fontSize,
    String? fontFamily,
    List<int>? boundingBox,
  }) {
    return TextElement(
      id: id,
      text: text ?? this.text,
      fontSize: fontSize ?? this.fontSize,
      fontFamily: fontFamily ?? this.fontFamily,
      boundingBox: boundingBox ?? this.boundingBox,
    );
  }

  factory TextElement.fromJson(Map<String, dynamic> json) {
    return TextElement(
      id: json['id'],
      text: json['text'],
      fontSize: json['fontSize'] ?? 16,
      fontFamily: json['fontFamily'] ?? 'Arial',
      boundingBox: List<int>.from(json['boundingBox'] ?? [0, 0, 0, 0]),
    );
  }
}
