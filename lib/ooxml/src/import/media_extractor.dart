import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:slide/document/models/deck_asset.dart';
import 'package:slide/ooxml/src/package/pptx_package.dart';

/// Extracts embedded media from a package to a working directory and hands back
/// file paths the model's ImageElement can reference.
///
/// The model references images by file path, not by embedded bytes, so imported
/// media is written to a per-import temp directory. Images are deduplicated by
/// content hash: a deck that uses one logo on every slide extracts it once,
/// which on a large deck is the difference between a few files and hundreds.
class MediaExtractor {
  MediaExtractor({required this.package, required this.workingDirectory});

  final PptxPackage package;
  final Directory workingDirectory;

  /// Content hash to written file path, so identical media is written once.
  final Map<String, String> _byHash = {};

  /// Part name to written file path, so the same part is not re-hashed.
  final Map<String, String> _byPart = {};

  final List<DeckAsset> _assets = [];

  List<DeckAsset> get assets => List.unmodifiable(_assets);

  /// Extracts the media part at [partName], returning the on-disk path, or null
  /// when the part is missing.
  String? extract(String partName) {
    final cachedPart = _byPart[partName];
    if (cachedPart != null) return cachedPart;

    if (!package.hasPart(partName)) return null;
    final Uint8List bytes;
    try {
      bytes = package.readPart(partName);
    } on Object {
      return null;
    }

    final digest = sha1.convert(bytes).toString();
    final cachedHash = _byHash[digest];
    if (cachedHash != null) {
      _byPart[partName] = cachedHash;
      return cachedHash;
    }

    final extension = _extensionOf(partName);
    final fileName = '$digest$extension';
    final file = File('${workingDirectory.path}${Platform.pathSeparator}$fileName');
    try {
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes, flush: true);
    } on FileSystemException {
      return null;
    }

    _byHash[digest] = file.path;
    _byPart[partName] = file.path;
    _assets.add(DeckAsset(
      id: digest,
      kind: DeckAssetKind.image,
      fileName: fileName,
      originPath: file.path,
    ));
    return file.path;
  }

  static String _extensionOf(String partName) {
    final dot = partName.lastIndexOf('.');
    if (dot < 0) return '';
    final ext = partName.substring(dot).toLowerCase();
    // Guard against a query-like suffix; media parts are plain names.
    return ext.length <= 5 ? ext : '';
  }
}
