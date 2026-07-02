import 'package:flutter/material.dart';

const String defaultFallbackHex = '#2196F3';

Color parseHexColor(String hex) {
  final String clean = hex.replaceAll('#', '').trim();
  final int? value = int.tryParse(clean.length == 6 ? clean : '', radix: 16);
  return Color(value == null ? 0xFF2196F3 : (0xFF000000 | value));
}

String colorToHex(Color color) {
  final rgb = color.withValues(alpha: 1.0);
  return '#${(rgb.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

bool isSameHexColor(String left, String right) {
  return left.replaceAll('#', '').toUpperCase() ==
      right.replaceAll('#', '').toUpperCase();
}

/// Perceptual brightness of a hex color (0 dark .. 1 light), using the
/// standard relative luminance weights.
double hexLuminance(String hex) {
  final color = parseHexColor(hex);
  return (0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b);
}

/// Default element color that stays visible on top of [backgroundHex]:
/// dark ink on light slides, light ink on dark slides.
String defaultInkColorFor(String backgroundHex) {
  return hexLuminance(backgroundHex) > 0.5 ? '#000000' : '#FFFFFF';
}
