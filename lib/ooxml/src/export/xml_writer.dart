/// Lightweight OOXML string builder with proper text escaping.
///
/// Building string fragments instead of using package:xml's tree API keeps each
/// writer file under 200 lines and gives full control over namespace prefixes,
/// which OOXML is strict about. Every text value flows through [esc] to
/// prevent malformed output.
library;

String esc(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');

/// Builds an XML element with [name], optional [attrs], and [body] text or
/// child XML fragments. Self-closes when [body] is null and [children] empty.
String el(
  String name, {
  Map<String, String> attrs = const {},
  String? body,
  List<String> children = const [],
}) {
  final attrStr = attrs.entries
      .where((e) => e.value.isNotEmpty)
      .map((e) => ' ${e.key}="${esc(e.value)}"')
      .join();
  if (body == null && children.isEmpty) return '<$name$attrStr/>';
  if (children.isEmpty) return '<$name$attrStr>$body</$name>';
  return '<$name$attrStr>${children.join()}</$name>';
}

/// Wraps a plain-text string in an element.
String elT(
  String name,
  String text, {
  Map<String, String> attrs = const {},
}) =>
    el(name, attrs: attrs, body: esc(text));

/// Emits the standard XML declaration header.
String xmlHeader() =>
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';

/// Converts a logical-pixel float to an EMU integer string.
String emu(num px) => (px * 9525).round().toString();

/// Converts degrees to OOXML rotation (60 000ths of a degree).
String rotDeg(num degrees) => (degrees * 60000).round().toString();

/// Converts an alpha multiplier (0.0–1.0) to OOXML per-mille (0–100 000).
String alphaPct(num alpha) => (alpha * 100000).round().toString();

/// Builds `<a:srgbClr val="RRGGBB"/>` from a hex colour (with or without #).
String srgbClr(String hex) => '<a:srgbClr val="${hex6(hex)}"/>';

/// Hex colour string with the leading `#` stripped and uppercased.
String hex6(String hex) =>
    hex.length >= 7 ? hex.substring(1, 7).toUpperCase() : 'FFFFFF';

/// Builds `<a:schemeClr val="accent1"/>` or similar for theme colour refs.
String schemeClr(String slot) => '<a:schemeClr val="$slot"/>';
