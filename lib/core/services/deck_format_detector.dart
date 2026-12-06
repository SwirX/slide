import 'dart:io';
import 'dart:typed_data';

/// Formats the editor can be asked to open.
enum DeckFormat {
  /// Native bundle: a zip carrying `sldeck.json`.
  sldeck,

  /// Legacy plain-JSON presentation written by early builds.
  legacyJson,

  /// PowerPoint package. Import lands in Wave 2 (T18-T28).
  pptx,

  /// PDF, handled by the existing segmentation import path.
  pdf,

  /// A raster image, handled by the image import path.
  image,

  /// Recognised container but not a deck, or nothing recognisable at all.
  unsupported;

  bool get isOpenable => this != unsupported;

  String get displayName => switch (this) {
        sldeck => 'Slide deck',
        legacyJson => 'legacy JSON presentation',
        pptx => 'PowerPoint presentation',
        pdf => 'PDF document',
        image => 'image',
        unsupported => 'unsupported file',
      };
}

/// Identifies what a file actually is before anything tries to parse it.
///
/// Extension alone is not enough: users rename files, and a `.json` that is
/// really a zip used to reach `readAsString` and throw an unhandled
/// `FileSystemException` on utf-8 decode. Sniffing the leading bytes turns that
/// crash into a named, reportable outcome.
class DeckFormatDetector {
  const DeckFormatDetector();

  /// Bytes read from the head of the file; enough for every signature below.
  static const int _sniffLength = 16;

  static const List<int> _zipSignature = [0x50, 0x4B];
  static const List<int> _pdfSignature = [0x25, 0x50, 0x44, 0x46];
  static const List<int> _pngSignature = [0x89, 0x50, 0x4E, 0x47];
  static const List<int> _jpegSignature = [0xFF, 0xD8, 0xFF];
  static const List<int> _gifSignature = [0x47, 0x49, 0x46, 0x38];

  static const Set<String> _imageExtensions = {
    'png',
    'jpg',
    'jpeg',
    'gif',
    'bmp',
    'webp',
  };

  DeckFormat detect(File file) {
    if (!file.existsSync()) return DeckFormat.unsupported;

    final extension = extensionOf(file.path);
    final head = _readHead(file);

    if (_startsWith(head, _pdfSignature)) return DeckFormat.pdf;
    if (_startsWith(head, _pngSignature) ||
        _startsWith(head, _jpegSignature) ||
        _startsWith(head, _gifSignature)) {
      return DeckFormat.image;
    }

    if (_startsWith(head, _zipSignature)) {
      // Both formats are zips, so the extension is the only cheap
      // discriminator; the deck codec re-checks for `sldeck.json` on load.
      if (extension == 'pptx' || extension == 'ppsx' || extension == 'potx') {
        return DeckFormat.pptx;
      }
      return DeckFormat.sldeck;
    }

    if (_looksLikeJsonObject(head)) return DeckFormat.legacyJson;

    if (_imageExtensions.contains(extension)) return DeckFormat.image;

    return DeckFormat.unsupported;
  }

  static String extensionOf(String path) {
    final separatorIndex = path.lastIndexOf(Platform.pathSeparator);
    final basename =
        separatorIndex < 0 ? path : path.substring(separatorIndex + 1);
    final dotIndex = basename.lastIndexOf('.');
    if (dotIndex <= 0) return '';
    return basename.substring(dotIndex + 1).toLowerCase();
  }

  Uint8List _readHead(File file) {
    RandomAccessFile? handle;
    try {
      handle = file.openSync();
      final length = file.lengthSync();
      final count = length < _sniffLength ? length : _sniffLength;
      if (count <= 0) return Uint8List(0);
      return handle.readSync(count);
    } on FileSystemException {
      return Uint8List(0);
    } finally {
      handle?.closeSync();
    }
  }

  static bool _startsWith(Uint8List bytes, List<int> signature) {
    if (bytes.length < signature.length) return false;
    for (var index = 0; index < signature.length; index++) {
      if (bytes[index] != signature[index]) return false;
    }
    return true;
  }

  /// Skips leading whitespace, then requires `{` or `[`.
  static bool _looksLikeJsonObject(Uint8List bytes) {
    for (final byte in bytes) {
      if (byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D) {
        continue;
      }
      return byte == 0x7B || byte == 0x5B;
    }
    return false;
  }
}
