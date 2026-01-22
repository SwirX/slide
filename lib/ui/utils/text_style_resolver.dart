import 'package:flutter/material.dart';
import 'package:slide/document/models/text_element.dart';

class TextLayoutResolution {
  final TextStyle style;
  final StrutStyle strutStyle;
  final TextAlign textAlign;
  final Alignment boxAlignment;

  const TextLayoutResolution({
    required this.style,
    required this.strutStyle,
    required this.textAlign,
    required this.boxAlignment,
  });
}

/// Single source of truth for turning a TextElement into concrete text
/// layout values, so canvas editing, previews, and presentations all render
/// typography identically.
TextLayoutResolution resolveTextLayout(TextElement element,
    {Color? colorOverride}) {
  final double fontSize = element.fontSize.toDouble();
  final Color color = colorOverride ?? Colors.white;
  final TextStyle style = TextStyle(
    fontSize: fontSize,
    height: 1.2,
    color: color,
    fontFamily: element.fontFamily,
    fontWeight: FontWeight.values.firstWhere(
      (weight) => weight.value == element.fontWeightValue,
      orElse: () => FontWeight.w400,
    ),
    fontStyle: element.isItalic ? FontStyle.italic : FontStyle.normal,
    decoration: TextDecoration.combine([
      if (element.isUnderline) TextDecoration.underline,
      if (element.isStrikethrough) TextDecoration.lineThrough,
    ]),
    decorationColor: color,
    decorationThickness: 1.4,
  );
  final StrutStyle strutStyle = StrutStyle(
    fontSize: fontSize,
    height: 1.2,
    forceStrutHeight: true,
    fontFamily: element.fontFamily,
    fontWeight: style.fontWeight,
    fontStyle: style.fontStyle,
  );
  final TextAlign textAlign = switch (element.horizontalAlignment) {
    'center' => TextAlign.center,
    'right' => TextAlign.right,
    _ => TextAlign.left,
  };
  final Alignment boxAlignment = Alignment(
    switch (element.horizontalAlignment) {
      'center' => 0.0,
      'right' => 1.0,
      _ => -1.0,
    },
    switch (element.verticalAlignment) {
      'center' => 0.0,
      'bottom' => 1.0,
      _ => -1.0,
    },
  );
  return TextLayoutResolution(
    style: style,
    strutStyle: strutStyle,
    textAlign: textAlign,
    boxAlignment: boxAlignment,
  );
}
