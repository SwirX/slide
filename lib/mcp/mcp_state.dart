import 'dart:io';

import 'package:slide/core/services/deck_bundle_codec.dart';
import 'package:slide/document/models/deck_manifest.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/ooxml/ooxml.dart';

/// In-memory state for a single MCP session: one deck, one file path.
class McpState {
  final DeckBundleCodec _codec = DeckBundleCodec();

  Presentation? presentation;
  String? filePath;

  void clear() {
    presentation = null;
    filePath = null;
  }

  void replace(Presentation p, String? path) {
    presentation = p;
    filePath = path;
  }

  void requirePresentation() {
    if (presentation == null) {
      throw StateError(
        'No presentation is loaded. Call create_presentation, load_presentation '
        'or import_pptx first.',
      );
    }
  }

  /// The loaded deck, or a thrown error explaining what to call first.
  Presentation requireDeck() {
    final deck = presentation;
    if (deck == null) {
      throw StateError(
        'No presentation is loaded. Call create_presentation, load_presentation '
        'or import_pptx first.',
      );
    }
    return deck;
  }

  Future<void> loadFromSldeck(String path) async {
    final deck = await _codec.readBundle(path);
    replace(deck.presentation, path);
  }

  Future<void> saveTo(String? explicitPath) async {
    requirePresentation();
    final target = explicitPath ?? filePath;
    if (target == null) {
      throw ArgumentError('Missing "path": this deck has never been saved');
    }
    await _codec.writeBundle(presentation!, target, mode: DeckSaveMode.full);
    filePath = target;
  }

  Future<ExportResult> exportToPptx(String path) async {
    requirePresentation();
    final result = PptxExporter().exportBytes(presentation!);
    await File(path).writeAsBytes(result.bytes);
    return result;
  }

  Future<void> importFromPptx(String path) async {
    final bytes = await File(path).readAsBytes();
    final mediaDir = await Directory.systemTemp.createTemp('slide_mcp_import_');
    final deck = await PptxImporter(mediaDirectory: mediaDir).importBytes(bytes);
    replace(deck.presentation, null);
  }
}
