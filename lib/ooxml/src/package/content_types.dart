import 'package:slide/ooxml/src/package/xml_lookup.dart';
import 'package:xml/xml.dart';

/// Parsed `[Content_Types].xml`.
///
/// Maps a part name to its MIME content type, which is how the importer tells a
/// slide part from a layout part without relying on the file's folder layout.
/// OOXML declares types two ways: `Default` by file extension, and `Override`
/// for a specific part; overrides win.
class ContentTypes {
  const ContentTypes._(this._defaults, this._overrides);

  final Map<String, String> _defaults;
  final Map<String, String> _overrides;

  static ContentTypes parse(String xml) {
    final XmlDocument document;
    try {
      document = XmlDocument.parse(xml);
    } on XmlException catch (error) {
      throw PptxFormatException(
        'content types are not valid XML: ${error.message}',
        partName: '[Content_Types].xml',
      );
    }

    final root = document.rootElement;
    final defaults = <String, String>{};
    final overrides = <String, String>{};

    for (final element in root.childrenNamed('Default')) {
      final extension = element.attr('Extension')?.toLowerCase();
      final type = element.attr('ContentType');
      if (extension != null && type != null) defaults[extension] = type;
    }
    for (final element in root.childrenNamed('Override')) {
      final partName = element.attr('PartName');
      final type = element.attr('ContentType');
      if (partName != null && type != null) {
        overrides[_normalize(partName)] = type;
      }
    }

    return ContentTypes._(defaults, overrides);
  }

  /// Content type for [partName], preferring an override over the extension
  /// default. Returns null when neither is declared.
  String? contentTypeOf(String partName) {
    final normalized = _normalize(partName);
    final override = _overrides[normalized];
    if (override != null) return override;

    final dot = normalized.lastIndexOf('.');
    if (dot < 0) return null;
    final extension = normalized.substring(dot + 1).toLowerCase();
    return _defaults[extension];
  }

  String? overrideFor(String partName) => _overrides[_normalize(partName)];

  String? defaultFor(String extension) => _defaults[extension.toLowerCase()];

  /// Every part explicitly declared with [contentType]. Only overrides carry a
  /// part name, so extension-defaulted parts are not enumerable here.
  List<String> partsWithContentType(String contentType) => [
        for (final entry in _overrides.entries)
          if (entry.value == contentType) entry.key,
      ];

  /// Part names are absolute and slash-rooted; normalise so lookups match
  /// regardless of a leading slash.
  static String _normalize(String partName) =>
      partName.startsWith('/') ? partName : '/$partName';
}
