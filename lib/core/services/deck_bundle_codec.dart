import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show ByteData, FontLoader, rootBundle;
import 'package:slide/document/models/deck_asset.dart';
import 'package:slide/document/models/deck_manifest.dart';
import 'package:slide/document/models/deck_migration.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/element_copy.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/media_element.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';

/// Raised when a .sldeck file cannot be trusted or parsed.
class DeckLoadException implements Exception {
  final String message;

  const DeckLoadException(this.message);

  @override
  String toString() => message;
}

class DeckLoadResult {
  final Presentation presentation;
  final DeckSaveMode saveMode;
  final DateTime savedAt;

  /// Set when the bundle was written by an older format and upgraded on read,
  /// so the UI can tell the user before an overwrite.
  final String? migratedFrom;

  const DeckLoadResult({
    required this.presentation,
    required this.saveMode,
    required this.savedAt,
    this.migratedFrom,
  });

  bool get wasMigrated => migratedFrom != null;
}

/// Reads and writes portable .sldeck archives.
///
/// A .sldeck file is a ZIP containing sldeck.json plus optional media/,
/// fonts/, and thumbs/ entries. Full saves embed every local image plus the
/// bundled typefaces referenced by text elements so the deck renders on any
/// machine; light saves carry only element data.
class DeckBundleCodec {
  static const String manifestEntryName = 'sldeck.json';
  static const String _mediaDir = 'media';
  static const String _fontDir = 'fonts';
  static const String _thumbDir = 'thumbs';
  static const String thumbPrefix = 'slide-';

  /// App-bundled typefaces eligible for embedding, keyed by family name.
  static const Map<String, String> bundledFonts = {
    'Inter': 'assets/fonts/Inter-Variable.ttf',
  };

  Future<void> writeBundle(
    Presentation presentation,
    String targetPath, {
    required DeckSaveMode mode,
    Map<String, Uint8List> importedFonts = const {},
  }) async {
    final archive = Archive();
    final assets = mode == DeckSaveMode.full
        ? await _collectAssets(presentation, archive, importedFonts)
        : <DeckAsset>[];

    final manifest = DeckManifest(
      saveMode: mode,
      savedAt: DateTime.now(),
      presentationJson: presentation.toJson(),
      assets: assets,
    );
    final manifestJson = const JsonEncoder.withIndent('  ').convert(manifest.toJson());
    archive.addFile(ArchiveFile.bytes(
      manifestEntryName,
      utf8.encode(manifestJson),
    ));

    // Write to a sibling temp file first so a crash mid-save can never leave
    // a truncated deck behind; only a complete archive replaces the target.
    final target = File(targetPath);
    final temp = File('$targetPath.tmp');
    await temp.writeAsBytes(ZipEncoder().encode(archive), flush: true);
    if (target.existsSync()) {
      final backup = File('$targetPath.bak');
      if (backup.existsSync()) backup.deleteSync();
      await target.rename(backup.path);
    }
    await temp.rename(targetPath);
  }

  Future<DeckLoadResult> readBundle(String filePath) async {
    final List<int> bytes;
    try {
      bytes = await File(filePath).readAsBytes();
    } on FileSystemException catch (error) {
      throw DeckLoadException('Cannot read deck: ${error.message}');
    }

    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      // A broken zip may still be recoverable from the .bak twin.
      throw const DeckLoadException(
          'This file is not a valid deck archive');
    }

    final ArchiveFile? manifestFile = archive.findFile(manifestEntryName);
    if (manifestFile == null) {
      throw const DeckLoadException('sldeck.json is missing from archive');
    }

    final Map<String, dynamic> manifestJson;
    try {
      manifestJson =
          jsonDecode(utf8.decode(manifestFile.content)) as Map<String, dynamic>;
    } catch (_) {
      throw const DeckLoadException('The deck manifest is corrupted');
    }
    final DeckManifest rawManifest;
    try {
      rawManifest = DeckManifest.fromJson(manifestJson);
    } on DeckFormatVersionException catch (error) {
      throw DeckLoadException(error.toString());
    }
    // sldeck-1 bundles are upgraded before the model sees them, so the model
    // layer only ever parses v2-shaped JSON.
    final manifest = DeckMigration.migrate(rawManifest);

    if (manifest.presentationJson.isEmpty ||
        !manifest.presentationJson.containsKey('slides')) {
      throw const DeckLoadException('The deck manifest has no slides');
    }

    final Presentation presentation;
    try {
      presentation =
          _migrateLegacyOpenShapes(Presentation.fromJson(manifest.presentationJson));
    } catch (_) {
      throw const DeckLoadException(
          'Deck contents use an unreadable format');
    }
    _restoreThumbnails(presentation, archive);

    if (manifest.assets.isNotEmpty) {
      await _remapMissingMedia(presentation, manifest.assets, archive);
      await _registerEmbeddedFonts(manifest.assets, archive);
    }

    return DeckLoadResult(
      presentation: presentation,
      saveMode: manifest.saveMode,
      savedAt: manifest.savedAt,
      migratedFrom: manifest.migratedFrom,
    );
  }

  /// Older saves encoded line/arrow direction as negative extents; rewrite
  /// those into canonical strips so every archive opens with valid geometry.
  Presentation _migrateLegacyOpenShapes(Presentation presentation) {
    for (final slide in presentation.slides) {
      for (var i = 0; i < slide.elements.length; i++) {
        final element = slide.elements[i];
        if (element is! ShapeElement) continue;
        final (box, rotation) = ShapeElement.sanitizeOpenBox(
            element.shapeType, element.boundingBox, element.rotation);
        if (identical(box, element.boundingBox)) continue;
        slide.elements[i] = element.copyWithFields(
            boundingBox: box, rotation: rotation);
      }
    }
    return presentation;
  }

  Future<List<DeckAsset>> _collectAssets(
    Presentation presentation,
    Archive archive,
    Map<String, Uint8List> importedFonts,
  ) async {
    final assets = <DeckAsset>[];
    var imageCounter = 0;

    for (final slide in presentation.slides) {
      if (slide.thumbnailBytes != null) {
        final thumbName = '$thumbPrefix${slide.id}.png';
        archive.addFile(ArchiveFile.bytes(_thumbPath(thumbName), slide.thumbnailBytes!));
        assets.add(DeckAsset(
          id: 'thumb-${slide.id}',
          kind: DeckAssetKind.thumbnail,
          fileName: thumbName,
          originPath: slide.id,
        ));
      }
    }

    for (final slide in presentation.slides) {
      for (final element in slide.elements) {
        if (element is MediaElement &&
            element.mediaSource == MediaSource.file &&
            element.mediaUrl.isNotEmpty) {
          final origin = element.mediaUrl;
          if (!File(origin).existsSync() ||
              assets.any((asset) => asset.originPath == origin)) {
            continue;
          }
          imageCounter += 1;
          final dotIndex = origin.lastIndexOf('.');
          final extension =
              dotIndex == -1 ? 'bin' : origin.substring(dotIndex + 1).toLowerCase();
          final fileName = 'media-$imageCounter.$extension';
          archive.addFile(ArchiveFile.bytes(
            '$_mediaDir/$fileName',
            await File(origin).readAsBytes(),
          ));
          assets.add(DeckAsset(
            id: 'media-$imageCounter',
            kind: DeckAssetKind.media,
            fileName: fileName,
            originPath: origin,
          ));
          continue;
        }
        if (element is! ImageElement || element.imageSource != ImageSource.file) {
          continue;
        }
        final origin = element.imageUrl;
        final alreadyCollected = assets.any((asset) => asset.originPath == origin);
        if (!File(origin).existsSync() || alreadyCollected) continue;

        imageCounter += 1;
        final dotIndex = origin.lastIndexOf('.');
        final extension =
            dotIndex == -1 ? 'png' : origin.substring(dotIndex + 1).toLowerCase();
        final fileName = 'img-$imageCounter.$extension';
        archive.addFile(ArchiveFile.bytes(
          '$_mediaDir/$fileName',
          await File(origin).readAsBytes(),
        ));
        assets.add(DeckAsset(
          id: 'img-$imageCounter',
          kind: DeckAssetKind.image,
          fileName: fileName,
          originPath: origin,
        ));
      }

      await _collectFonts(slide, archive, assets, importedFonts);
    }
    return assets;
  }

  Future<void> _collectFonts(
    Slide slide,
    Archive archive,
    List<DeckAsset> assets,
    Map<String, Uint8List> importedFonts,
  ) async {
    final families = <String>{};
    for (final element in slide.elements) {
      if (element is TextElement &&
          (bundledFonts.containsKey(element.fontFamily) ||
              importedFonts.containsKey(element.fontFamily))) {
        families.add(element.fontFamily);
      }
    }
    for (final family in families) {
      try {
        final Uint8List fontBytes;
        final String name;
        if (importedFonts.containsKey(family)) {
          fontBytes = importedFonts[family]!;
          name = '${family.replaceAll(' ', '_')}.ttf';
        } else {
          final ByteData data = await rootBundle.load(bundledFonts[family]!);
          fontBytes = data.buffer.asUint8List();
          name = bundledFonts[family]!.split('/').last;
        }
        archive.addFile(ArchiveFile.bytes('$_fontDir/$name', fontBytes));
        assets.add(DeckAsset(
          id: 'font-${family.toLowerCase()}',
          kind: DeckAssetKind.font,
          fileName: name,
          originPath: family,
        ));
      } on Object {
        // The bundled typeface is unavailable: a stripped build that does not
        // ship it, or a headless save with no asset bundle. Embedding a font is
        // an optimisation, so skipping it must not fail the save.
        continue;
      }
    }
  }

  void _restoreThumbnails(Presentation presentation, Archive archive) {
    for (final slide in presentation.slides) {
      final thumb = archive.findFile(_thumbPath('$thumbPrefix${slide.id}.png'));
      if (thumb != null) {
        slide.thumbnailBytes = thumb.content;
      }
    }
  }

  Future<void> _remapMissingMedia(
    Presentation presentation,
    List<DeckAsset> assets,
    Archive archive,
  ) async {
    final missingByOrigin = <String, DeckAsset>{
      for (final asset in assets)
        if (asset.kind == DeckAssetKind.image && !File(asset.originPath).existsSync())
          asset.originPath: asset,
    };
    if (missingByOrigin.isEmpty) return;

    final extractDir = await _extractionDirectory();
    for (final entry in missingByOrigin.entries) {
      final archived = archive.findFile('$_mediaDir/${entry.value.fileName}');
      if (archived == null) continue;
      final target = File('${extractDir.path}${Platform.pathSeparator}${entry.value.fileName}');
      await target.writeAsBytes(archived.content, flush: true);
      _replaceImageUrl(presentation, entry.key, target.path);
    }
  }

  Future<void> _registerEmbeddedFonts(List<DeckAsset> assets, Archive archive) async {
    for (final asset in assets) {
      if (asset.kind != DeckAssetKind.font) continue;
      final archived = archive.findFile('$_fontDir/${asset.fileName}');
      if (archived == null) continue;

      final bytes = archived.content;
      final loader = FontLoader(asset.originPath)
        ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
      try {
        await loader.load();
      } catch (_) {
        continue;
      }
    }
  }

  void _replaceImageUrl(Presentation presentation, String from, String to) {
    void walkElements(List<Element> elements) {
      for (var i = 0; i < elements.length; i++) {
        final element = elements[i];
        if (element is GroupElement) {
          walkElements(element.elements);
        } else if (element is ImageElement && element.imageUrl == from) {
          elements[i] = element.copyWith(imageUrl: to);
        } else if (element is MediaElement && element.mediaUrl == from) {
          elements[i] = element.copyWith(mediaUrl: to);
        }
      }
    }

    for (final slide in presentation.slides) {
      walkElements(slide.elements);
    }
  }

  Future<Directory> _extractionDirectory() async {
    final base = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}slide_decks',
    );
    if (!base.existsSync()) base.createSync(recursive: true);
    return Directory(
      '${base.path}${Platform.pathSeparator}deck-${DateTime.now().millisecondsSinceEpoch}',
    ).create(recursive: true);
  }

  String _thumbPath(String fileName) => '$_thumbDir/$fileName';

  /// Home-screen helper: pulls just the first slide's thumbnail out of an
  /// archive without rebuilding the whole Presentation. Returns null for
  /// unreadable files, legacy saves without thumbs, or missing files.
  static Uint8List? readFirstThumbnailSync(String filePath) {
    try {
      final bytes = File(filePath).readAsBytesSync();
      final archive = ZipDecoder().decodeBytes(bytes);
      final manifestFile = archive.findFile(manifestEntryName);
      if (manifestFile == null) return null;
      final manifest =
          jsonDecode(utf8.decode(manifestFile.content)) as Map<String, dynamic>;
      final slides = ((manifest['presentation'] as Map<String, dynamic>?)
          ?['slides']) as List<dynamic>?;
      if (slides == null || slides.isEmpty) return null;
      final slideId = (slides.first as Map<String, dynamic>)['id'] as String?;
      if (slideId == null) return null;
      final thumbName = '$thumbPrefix$slideId.png';
      final thumb = archive.findFile('$_thumbDir/$thumbName');
      return thumb?.content;
    } catch (_) {
      return null;
    }
  }
}
