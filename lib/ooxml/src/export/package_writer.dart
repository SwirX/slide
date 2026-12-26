import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';

const _r = Ooxml.relationships;
const _ct = Ooxml.contentTypes;

/// A part the package must declare in `[Content_Types].xml`.
class ContentTypePart {
  const ContentTypePart({
    required this.partName,
    required this.contentType,
    this.defaultExtension,
  });

  final String partName;
  final String contentType;
  final String? defaultExtension;
}

/// Collects parts and builds the zip bytes for a PPTX package.
class PptxPackageWriter {
  final Map<String, Uint8List> _parts = {};

  void addUtf8(String name, String content) =>
      _parts[name] = Uint8List.fromList(utf8.encode(content));

  void addBytes(String name, Uint8List bytes) => _parts[name] = bytes;

  bool has(String name) => _parts.containsKey(name);

  /// Builds `[Content_Types].xml` from [parts] and returns the full bytes.
  Uint8List buildContentTypes(List<ContentTypePart> parts) {
    final defaults = <String, String>{
      'rels': 'application/vnd.openxmlformats-package.relationships+xml',
      'xml': 'application/xml',
      'png': 'image/png',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
    };
    for (final part in parts) {
      final ext = part.defaultExtension;
      if (ext != null && !defaults.containsKey(ext)) {
        defaults[ext] = part.contentType;
      }
    }
    final overrides = parts
        .where((p) => p.defaultExtension == null)
        .map((p) =>
            '<Override PartName="${p.partName}" ContentType="${p.contentType}"/>')
        .join();

    final buffer = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<Types xmlns="$_ct">');
    for (final e in defaults.entries) {
      buffer.write('<Default Extension="${e.key}" '
          'ContentType="${e.value}"/>');
    }
    buffer
      ..write(overrides)
      ..write('</Types>');
    return Uint8List.fromList(utf8.encode(buffer.toString()));
  }

  /// Builds a `.rels` file with explicit (relId, type, target) triples.
  Uint8List relsXml(List<({String id, String type, String target})> rels) {
    final buffer = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<Relationships xmlns="$_r">');
    for (final rel in rels) {
      buffer.write('<Relationship Id="${rel.id}" Type="${rel.type}" '
          'Target="${rel.target}"/>');
    }
    buffer.write('</Relationships>');
    return Uint8List.fromList(utf8.encode(buffer.toString()));
  }

  /// Zips everything into the final .pptx bytes.
  Uint8List build() {
    final archive = Archive();
    _parts.forEach((name, bytes) {
      archive.addFile(ArchiveFile.bytes(name, bytes));
    });
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }
}