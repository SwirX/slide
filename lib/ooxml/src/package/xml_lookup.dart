import 'package:xml/xml.dart';

/// Raised when a package is unreadable, encrypted, or structurally invalid.
///
/// Import never degrades a corrupt file into an empty deck: callers see the
/// failure and can report it rather than silently opening a blank presentation.
class PptxFormatException implements Exception {
  const PptxFormatException(this.message, {this.partName});

  final String message;
  final String? partName;

  @override
  String toString() => partName == null
      ? 'PptxFormatException: $message'
      : 'PptxFormatException in $partName: $message';
}

/// The OOXML namespaces the readers reference, in one place so a typo cannot
/// silently break element lookups.
abstract final class Ooxml {
  static const String contentTypes =
      'http://schemas.openxmlformats.org/package/2006/content-types';
  static const String relationships =
      'http://schemas.openxmlformats.org/package/2006/relationships';
  static const String officeDocumentRelationships =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

  /// PresentationML.
  static const String presentationml =
      'http://schemas.openxmlformats.org/presentationml/2006/main';

  /// DrawingML.
  static const String drawingml =
      'http://schemas.openxmlformats.org/drawingml/2006/main';

  static const String chart =
      'http://schemas.openxmlformats.org/drawingml/2006/chart';

  static const String slideRelationship =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide';
  static const String slideLayoutRelationship =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout';
  static const String slideMasterRelationship =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster';
  static const String themeRelationship =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme';
  static const String notesSlideRelationship =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/notesSlide';
  static const String imageRelationship =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/image';
  static const String hyperlinkRelationship =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/hyperlink';
  static const String chartRelationship =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/chart';
  static const String commentsRelationship =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/comments';
}

/// XML lookup helpers that ignore namespace prefixes.
///
/// OOXML files use inconsistent prefixes (`a:`, `p:`, or a default namespace),
/// so matching on the local name is the only reliable approach. Written as
/// extensions rather than a utility class so the reader code reads close to the
/// XML structure it walks.
extension XmlLocalLookup on XmlElement {
  /// First direct child with local name [localName], or null.
  XmlElement? childNamed(String localName) {
    for (final element in childElements) {
      if (element.name.local == localName) return element;
    }
    return null;
  }

  /// Direct children with local name [localName].
  Iterable<XmlElement> childrenNamed(String localName) =>
      childElements.where((element) => element.name.local == localName);

  /// First descendant with local name [localName] in document order, or null.
  ///
  /// Used where the OOXML nesting is deep and stable (a run's `rPr/solidFill`),
  /// so a full path walk would be noise.
  XmlElement? descend(String localName) {
    for (final element in descendantElements) {
      if (element.name.local == localName) return element;
    }
    return null;
  }

  /// All descendants with local name [localName], document order.
  Iterable<XmlElement> descendAll(String localName) =>
      descendantElements.where((element) => element.name.local == localName);

  /// Attribute by local name, ignoring prefix. Handles both `val` and `a:val`.
  String? attr(String localName) {
    for (final attribute in attributes) {
      if (attribute.name.local == localName) return attribute.value;
    }
    return null;
  }

  /// Relationship id attribute (`r:id`).
  ///
  /// An element like `<p:sldId id="256" r:id="rId7"/>` has two attributes whose
  /// local name is `id`; [attr] would return the slide id, not the relationship
  /// id. This matches the one in the relationships namespace specifically.
  String? relId() {
    for (final attribute in attributes) {
      if (attribute.name.local == 'id' &&
          attribute.name.namespaceUri == Ooxml.officeDocumentRelationships) {
        return attribute.value;
      }
    }
    // Fall back to a prefixed lookup for documents that declare the namespace
    // unusually; `embed` is the other common relationship-id attribute.
    for (final attribute in attributes) {
      final qualified = attribute.name.qualified;
      if (qualified == 'r:id' || qualified == 'r:embed') {
        return attribute.value;
      }
    }
    return null;
  }

  /// Attribute parsed as int, or [fallback].
  int intAttr(String localName, {int fallback = 0}) {
    final raw = attr(localName);
    if (raw == null) return fallback;
    return int.tryParse(raw) ?? fallback;
  }

  /// Attribute parsed as double, or [fallback].
  double doubleAttr(String localName, {double fallback = 0}) {
    final raw = attr(localName);
    if (raw == null) return fallback;
    return double.tryParse(raw) ?? fallback;
  }

  /// Attribute parsed as an OOXML boolean. `1`/`true`/`on` are true.
  bool boolAttr(String localName, {bool fallback = false}) {
    final raw = attr(localName)?.toLowerCase();
    if (raw == null) return fallback;
    return raw == '1' || raw == 'true' || raw == 'on';
  }
}

/// Walks a path of local names, returning the first matching element or null.
///
/// `element.path(['txBody', 'p', 'r'])` reads the first run of the first
/// paragraph, without caring what namespace prefixes the file used.
XmlElement? elementPath(XmlElement root, List<String> localNames) {
  var current = root;
  for (final name in localNames) {
    final next = current.childNamed(name);
    if (next == null) return null;
    current = next;
  }
  return current;
}
