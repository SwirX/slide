import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show FontLoader;
import 'package:path/path.dart' as p;

/// Session-wide font registry.
///
/// Discovers system typefaces via fontconfig on Linux, and lets the user
/// import .ttf/.otf files which are registered at runtime with FontLoader so
/// they render immediately. Imported bytes are kept so deck exports can embed
/// them for portability.
class FontLibraryService {
  FontLibraryService._();

  static final FontLibraryService instance = FontLibraryService._();

  final Map<String, Uint8List> importedFonts = {};
  List<String>? _systemFamilies;

  Future<List<String>> systemFamilies() async {
    if (_systemFamilies != null) return _systemFamilies!;
    try {
      final result = await Process.run('fc-list', const ['--format', '%{family}\n']);
      if (result.exitCode != 0) {
        _systemFamilies = const [];
        return _systemFamilies!;
      }
      final families = <String>{};
      for (final line in (result.stdout as String).split('\n')) {
        for (final family in line.split(',')) {
          final name = family.trim();
          if (name.isNotEmpty) families.add(name);
        }
      }
      _systemFamilies = families.toList()..sort();
    } catch (_) {
      _systemFamilies = const [];
    }
    return _systemFamilies!;
  }

  /// Registers a user-provided font file under its filename stem and keeps
  /// the bytes for later embedding into .sldeck exports.
  Future<String> importFontBytes(String fileName, Uint8List bytes) async {
    final family = p.basenameWithoutExtension(fileName).replaceAll('_', ' ');
    final loader = FontLoader(family)
      ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    await loader.load();
    importedFonts[family] = bytes;
    return family;
  }

  Future<String> importFontFile(String filePath) {
    return importFontBytes(p.basename(filePath), File(filePath).readAsBytesSync());
  }
}
