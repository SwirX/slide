import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:slide/ooxml/src/package/content_types.dart';
import 'package:slide/ooxml/src/package/part_rels.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';
import 'package:xml/xml.dart';

/// Zip-backed read access to a .pptx package and its part graph.
///
/// A thin, cached layer over the `archive` package: parts are decompressed
/// lazily and their parsed rels memoised, because the importer reads a slide's
/// rels several times while resolving its images, layout and notes.
class PptxPackage {
  PptxPackage._(this._files, this._contentTypes);

  final Map<String, ArchiveFile> _files;
  final ContentTypes _contentTypes;

  final Map<String, PartRels> _relsCache = {};
  String? _presentationPartName;

  /// The presentation content type, which anchors the part graph.
  static const String _presentationType =
      'application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml';
  static const String _slideType =
      'application/vnd.openxmlformats-officedocument.presentationml.slide+xml';

  static PptxPackage open(Uint8List bytes) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } on Object {
      throw const PptxFormatException('file is not a readable zip archive');
    }

    final files = <String, ArchiveFile>{};
    for (final file in archive.files) {
      if (file.isFile) files['/${file.name}'] = file;
    }

    if (files.containsKey('/EncryptedPackage') ||
        files.containsKey('/EncryptionInfo')) {
      throw const PptxFormatException(
        'the presentation is password-protected and cannot be opened',
      );
    }

    final contentTypesFile = files['/[Content_Types].xml'];
    if (contentTypesFile == null) {
      throw const PptxFormatException(
        'not an Office Open XML package: [Content_Types].xml is missing',
      );
    }

    final contentTypes = ContentTypes.parse(
      utf8.decode(contentTypesFile.content as List<int>),
    );
    return PptxPackage._(files, contentTypes);
  }

  ContentTypes get contentTypes => _contentTypes;

  List<String> listParts() => _files.keys.toList()..sort();

  bool hasPart(String partName) => _files.containsKey(_normalize(partName));

  Uint8List readPart(String partName) {
    final file = _files[_normalize(partName)];
    if (file == null) {
      throw PptxFormatException('part not found', partName: partName);
    }
    // archive returns the content as a List<int>; copy into a Uint8List so
    // callers get a typed view for utf8/image decoding.
    return Uint8List.fromList(file.content as List<int>);
  }

  String readPartAsString(String partName) =>
      utf8.decode(readPart(partName));

  /// Parsed XML for [partName].
  XmlDocument readPartAsXml(String partName) {
    try {
      return XmlDocument.parse(readPartAsString(partName));
    } on XmlException catch (error) {
      throw PptxFormatException(
        'part is not valid XML: ${error.message}',
        partName: partName,
      );
    }
  }

  /// Parsed, cached relationships for [partName]. A part with no `.rels` file
  /// yields an empty set rather than throwing.
  PartRels rels(String partName) {
    final normalized = _normalize(partName);
    final cached = _relsCache[normalized];
    if (cached != null) return cached;

    final relsPart = PartRels.relsPartFor(normalized);
    final PartRels resolved;
    if (hasPart(relsPart)) {
      resolved = PartRels.parse(
        readPartAsString(relsPart),
        ownerPartName: normalized,
      );
    } else {
      resolved = PartRels.empty(normalized);
    }
    _relsCache[normalized] = resolved;
    return resolved;
  }

  /// The main presentation part, found via the package root relationships,
  /// falling back to the content-type override.
  String get presentationPartName {
    final cached = _presentationPartName;
    if (cached != null) return cached;

    final rootRels = rels('/');
    final byType =
        rootRels.targetsWithType(Ooxml.officeDocumentRelationships);
    // The office-document relationship points at the presentation part.
    for (final candidate in byType) {
      if (_contentTypes.contentTypeOf(candidate) == _presentationType) {
        return _presentationPartName = candidate;
      }
    }

    final overrides = _contentTypes.partsWithContentType(_presentationType);
    if (overrides.isNotEmpty) {
      return _presentationPartName = overrides.first;
    }

    // Last resort: the conventional location.
    if (hasPart('/ppt/presentation.xml')) {
      return _presentationPartName = '/ppt/presentation.xml';
    }
    throw const PptxFormatException('presentation part not found');
  }

  /// Slide parts in `p:sldIdLst` order, which is presentation order. Zip entry
  /// order is not presentation order, so this walks the id list and resolves
  /// each `r:id` through the presentation's relationships.
  List<String> slidePartNames() {
    final presentationPart = presentationPartName;
    final document = readPartAsXml(presentationPart);
    final relationships = rels(presentationPart);

    final idList = document.rootElement.childNamed('sldIdLst');
    if (idList == null) return const [];

    final slides = <String>[];
    for (final sldId in idList.childrenNamed('sldId')) {
      final relId = sldId.relId();
      if (relId == null) continue;
      final target = relationships.absoluteTargetOf(relId);
      if (target != null && _contentTypes.contentTypeOf(target) == _slideType) {
        slides.add(target);
      }
    }
    return slides;
  }

  /// Layout part backing [slidePartName], via its slide-layout relationship.
  String? slideLayoutFor(String slidePartName) => rels(slidePartName)
      .targetsWithType(Ooxml.slideLayoutRelationship)
      .firstOrNull;

  /// Master part backing [layoutPartName].
  String? slideMasterFor(String layoutPartName) => rels(layoutPartName)
      .targetsWithType(Ooxml.slideMasterRelationship)
      .firstOrNull;

  /// Notes slide for [slidePartName], if it has one.
  String? notesSlideFor(String slidePartName) => rels(slidePartName)
      .targetsWithType(Ooxml.notesSlideRelationship)
      .firstOrNull;

  /// Theme part for [partName] (a slide, layout or master).
  String? themeFor(String partName) =>
      rels(partName).targetsWithType(Ooxml.themeRelationship).firstOrNull;

  /// Theme reached from the first slide master, which is where a deck's
  /// primary theme lives.
  String? primaryThemePartName() {
    final slides = slidePartNames();
    if (slides.isEmpty) return null;
    final layout = slideLayoutFor(slides.first);
    if (layout == null) return null;
    final master = slideMasterFor(layout);
    if (master == null) return null;
    return themeFor(master);
  }

  static String _normalize(String partName) =>
      partName.startsWith('/') ? partName : '/$partName';
}

extension _FirstOrNull<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
