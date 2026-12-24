import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slide/core/services/deck_format_detector.dart';
import 'package:slide/core/services/document_storage.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';

void main() {
  late Directory workspace;

  setUp(() {
    workspace = Directory.systemTemp.createTempSync('slide_format_detect_');
  });

  tearDown(() {
    if (workspace.existsSync()) workspace.deleteSync(recursive: true);
  });

  File write(String name, List<int> bytes) {
    final file = File('${workspace.path}/$name');
    file.writeAsBytesSync(bytes, flush: true);
    return file;
  }

  group('DeckFormatDetector', () {
    const detector = DeckFormatDetector();

    test('identifies a pptx by zip signature plus extension', () {
      final archive = Archive();
      final payload = utf8.encode('<Types/>');
      archive.addFile(
        ArchiveFile('[Content_Types].xml', payload.length, payload),
      );
      final file = write('deck.pptx', ZipEncoder().encode(archive));

      expect(detector.detect(file), DeckFormat.pptx);
    });

    test('identifies a sldeck bundle by zip signature', () {
      final archive = Archive();
      final payload = utf8.encode('{"formatVersion":"sldeck-1"}');
      archive.addFile(ArchiveFile('sldeck.json', payload.length, payload));
      final file = write('deck.sldeck', ZipEncoder().encode(archive));

      expect(detector.detect(file), DeckFormat.sldeck);
    });

    test('identifies legacy json regardless of leading whitespace', () {
      final file = write('deck.json', utf8.encode('\n\t  {"id":"x"}'));

      expect(detector.detect(file), DeckFormat.legacyJson);
    });

    test('identifies a pdf by header', () {
      final file = write('doc.pdf', utf8.encode('%PDF-1.7\nrest'));

      expect(detector.detect(file), DeckFormat.pdf);
    });

    test('identifies png and jpeg by magic bytes', () {
      final png = write(
        'image.bin',
        [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
      );
      final jpeg = write('photo.bin', [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);

      expect(detector.detect(png), DeckFormat.image);
      expect(detector.detect(jpeg), DeckFormat.image);
    });

    test('falls back to unsupported for arbitrary binary', () {
      final file = write('mystery.bin', [0x00, 0x01, 0x02, 0x03, 0x04]);

      expect(detector.detect(file), DeckFormat.unsupported);
    });

    test('treats a missing file as unsupported rather than throwing', () {
      final missing = File('${workspace.path}/absent.sldeck');

      expect(detector.detect(missing), DeckFormat.unsupported);
    });

    test('treats an empty file as unsupported', () {
      final file = write('empty.json', const <int>[]);

      expect(detector.detect(file), DeckFormat.unsupported);
    });
  });

  group('DocumentStorage.load', () {
    const storage = DocumentStorage();

    test('round-trips a legacy json presentation', () async {
      final deck = Presentation(
        id: 'deck-1',
        title: 'Round trip',
        slides: [
          Slide(
            id: 'slide-1',
            title: 'One',
            elements: [TextElement.plain(id: 'text-1', text: 'Body')],
          ),
        ],
      );
      final path = '${workspace.path}/legacy.json';
      await storage.save(deck, path);

      final loaded = await storage.load(File(path));

      expect(loaded.title, 'Round trip');
      expect(loaded.slides.single.elements.single, isA<TextElement>());
    });

    test('reports a pptx instead of crashing on utf-8 decode', () async {
      // Regression: a real .pptx reached readAsString and threw an unhandled
      // FileSystemException on decode.
      final archive = Archive();
      final payload = Uint8List.fromList(
        List<int>.generate(512, (index) => (index * 7) % 256),
      );
      archive.addFile(
        ArchiveFile('ppt/presentation.xml', payload.length, payload),
      );
      final file = write('ExpertSystem_FR.pptx', ZipEncoder().encode(archive));

      await expectLater(
        storage.load(file),
        throwsA(
          isA<DocumentLoadException>()
              .having(
                (error) => error.detectedFormat,
                'detectedFormat',
                DeckFormat.pptx,
              )
              .having(
                (error) => error.message,
                'message',
                contains('PowerPoint import is not available yet'),
              ),
        ),
      );
    });

    test('points a sldeck bundle at the deck reader', () async {
      final archive = Archive();
      final payload = utf8.encode('{"formatVersion":"sldeck-1"}');
      archive.addFile(ArchiveFile('sldeck.json', payload.length, payload));
      final file = write('bundle.sldeck', ZipEncoder().encode(archive));

      await expectLater(
        storage.load(file),
        throwsA(
          isA<DocumentLoadException>().having(
            (error) => error.detectedFormat,
            'detectedFormat',
            DeckFormat.sldeck,
          ),
        ),
      );
    });

    test('reports a pdf with the import hint', () async {
      final file = write('slides.pdf', utf8.encode('%PDF-1.4\n%%EOF'));

      await expectLater(
        storage.load(file),
        throwsA(
          isA<DocumentLoadException>().having(
            (error) => error.message,
            'message',
            contains('File > Import PDF'),
          ),
        ),
      );
    });

    test('reports malformed json with a parse message', () async {
      final file = write('broken.json', utf8.encode('{"id": '));

      await expectLater(
        storage.load(file),
        throwsA(
          isA<DocumentLoadException>().having(
            (error) => error.message,
            'message',
            contains('not valid JSON'),
          ),
        ),
      );
    });

    test('reports json that is not a presentation object', () async {
      final file = write('array.json', utf8.encode('[1, 2, 3]'));

      await expectLater(
        storage.load(file),
        throwsA(isA<DocumentLoadException>()),
      );
    });

    test('reports a missing file by name', () async {
      await expectLater(
        storage.load(File('${workspace.path}/nope.json')),
        throwsA(
          isA<DocumentLoadException>().having(
            (error) => error.message,
            'message',
            contains('File not found'),
          ),
        ),
      );
    });
  });
}
