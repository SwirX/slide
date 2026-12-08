import 'dart:convert';
import 'dart:io';

import 'package:slide/core/services/deck_format_detector.dart';
import 'package:slide/document/models/presentation.dart';

/// Raised when a file cannot be opened as a presentation, with a message meant
/// for the user rather than a stack trace.
class DocumentLoadException implements Exception {
  final String message;

  /// What the file turned out to be, when that could be determined.
  final DeckFormat? detectedFormat;

  const DocumentLoadException(this.message, {this.detectedFormat});

  @override
  String toString() => message;
}

/// Reads and writes the legacy plain-JSON presentation format.
///
/// Every failure path raises [DocumentLoadException]: the previous version let
/// a utf-8 decode error escape as an unhandled `FileSystemException` when a
/// binary file (a .pptx, for instance) reached [load].
class DocumentStorage {
  const DocumentStorage({DeckFormatDetector? detector})
      : _detector = detector ?? const DeckFormatDetector();

  final DeckFormatDetector _detector;

  Future<void> save(Presentation presentation, String filePath) async {
    final file = File(filePath);
    await file.parent.create(recursive: true);
    // Temp-then-rename so an interrupted write cannot truncate an existing
    // document.
    final temp = File('$filePath.tmp');
    await temp.writeAsString(jsonEncode(presentation.toJson()), flush: true);
    await temp.rename(filePath);
  }

  Future<Presentation> load(File file) async {
    if (!await file.exists()) {
      throw DocumentLoadException('File not found: ${file.path}');
    }

    final format = _detector.detect(file);
    switch (format) {
      case DeckFormat.legacyJson:
        return _loadLegacyJson(file);
      case DeckFormat.sldeck:
        throw const DocumentLoadException(
          'This is a Slide deck bundle. Open it with File > Open instead.',
          detectedFormat: DeckFormat.sldeck,
        );
      case DeckFormat.pptx:
        throw const DocumentLoadException(
          'PowerPoint import is not available yet. '
          'Convert the file to PDF and use File > Import PDF in the meantime.',
          detectedFormat: DeckFormat.pptx,
        );
      case DeckFormat.pdf:
        throw const DocumentLoadException(
          'This is a PDF. Use File > Import PDF to bring its pages in as '
          'editable slides.',
          detectedFormat: DeckFormat.pdf,
        );
      case DeckFormat.image:
        throw const DocumentLoadException(
          'This is an image, not a presentation. Use Insert > Image to place '
          'it on a slide.',
          detectedFormat: DeckFormat.image,
        );
      case DeckFormat.unsupported:
        throw DocumentLoadException(
          'Unrecognised file format: ${file.path}',
          detectedFormat: DeckFormat.unsupported,
        );
    }
  }

  Future<Presentation> _loadLegacyJson(File file) async {
    final String source;
    try {
      source = await file.readAsString();
    } on FileSystemException catch (error) {
      throw DocumentLoadException(
        'Could not read the file: ${error.message}',
        detectedFormat: DeckFormat.legacyJson,
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw DocumentLoadException(
        'The document is not valid JSON: ${error.message}',
        detectedFormat: DeckFormat.legacyJson,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const DocumentLoadException(
        'The document is JSON but not a presentation object.',
        detectedFormat: DeckFormat.legacyJson,
      );
    }

    try {
      return Presentation.fromJson(decoded);
    } on Object catch (error) {
      throw DocumentLoadException(
        'The document is missing fields this version needs: $error',
        detectedFormat: DeckFormat.legacyJson,
      );
    }
  }

  Future<bool> deleteFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) return false;
    await file.delete();
    return true;
  }
}
