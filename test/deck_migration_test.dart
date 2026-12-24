import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slide/core/services/deck_bundle_codec.dart';
import 'package:slide/document/models/deck/slide_size.dart';
import 'package:slide/document/models/deck_manifest.dart';
import 'package:slide/document/models/deck_migration.dart';
import 'package:slide/document/models/geometry/geometry_ref.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/text_element.dart';

/// A `sldeck-1` manifest with one slide carrying a text element and a shape.
Map<String, dynamic> legacyManifest() => {
      'formatVersion': 'sldeck-1',
      'saveMode': 'light',
      'savedAt': '2026-01-01T00:00:00.000Z',
      'presentation': {
        'id': 'deck-1',
        'title': 'Legacy deck',
        'slides': [
          {
            'id': 'slide-1',
            'title': 'One',
            'backgroundColorHex': '#101014',
            'notes': 'legacy notes',
            'morphTransition': false,
            'morphDurationMs': 450,
            'morphLinks': <String, String>{},
            'animations': <dynamic>[],
            'elements': [
              {
                'id': 'text-1',
                'type': 'text',
                'text': 'Legacy body',
                'fontSize': 22,
                'fontFamily': 'Georgia',
                'fontWeightValue': 600,
                'isItalic': true,
                'isUnderline': false,
                'isStrikethrough': false,
                'horizontalAlignment': 'center',
                'verticalAlignment': 'middle',
                'boundingBox': [10, 20, 300, 60],
              },
              {
                'id': 'shape-1',
                'type': 'shape',
                'shapeType': 'triangle',
                'boundingBox': [400, 100, 200, 200],
                'fillColorHex': '#4CAF50',
              },
              {
                'id': 'group-1',
                'type': 'group',
                'boundingBox': [0, 0, 100, 100],
                'elements': [
                  {
                    'id': 'shape-2',
                    'type': 'shape',
                    'shapeType': 'circle',
                    'boundingBox': [0, 0, 50, 50],
                  },
                ],
              },
            ],
          },
        ],
        'customCurves': <dynamic>[],
      },
      'assets': <dynamic>[],
    };

void main() {
  group('DeckManifest', () {
    test('current version is sldeck-2 and sldeck-1 is still readable', () {
      expect(DeckManifest.currentFormatVersion, 'sldeck-2');
      expect(DeckManifest.readableVersions, contains('sldeck-1'));
      expect(DeckManifest.readableVersions, contains('sldeck-2'));
    });

    test('a future format version is rejected by name', () {
      expect(
        () => DeckManifest.fromJson({
          ...legacyManifest(),
          'formatVersion': 'sldeck-9',
        }),
        throwsA(
          isA<DeckFormatVersionException>()
              .having((e) => e.foundVersion, 'foundVersion', 'sldeck-9')
              .having(
                (e) => e.toString(),
                'message',
                contains('newer version of Slide'),
              ),
        ),
      );
    });

    test('a manifest with no version is treated as sldeck-1', () {
      final manifest = legacyManifest()..remove('formatVersion');

      expect(
        DeckManifest.fromJson(manifest).formatVersion,
        DeckManifest.legacyFormatVersion,
      );
    });

    test('migratedFrom round-trips', () {
      final manifest = DeckManifest.fromJson({
        ...legacyManifest(),
        'formatVersion': 'sldeck-2',
        'migratedFrom': 'sldeck-1',
      });

      expect(manifest.wasMigrated, isTrue);
      expect(manifest.toJson()['migratedFrom'], 'sldeck-1');
    });
  });

  group('DeckMigration', () {
    test('upgrades the manifest version and records the origin', () {
      final migrated =
          DeckMigration.migrate(DeckManifest.fromJson(legacyManifest()));

      expect(migrated.formatVersion, 'sldeck-2');
      expect(migrated.migratedFrom, 'sldeck-1');
    });

    test('a v2 manifest passes through untouched', () {
      final v2 = DeckManifest.fromJson({
        ...legacyManifest(),
        'formatVersion': 'sldeck-2',
      });

      expect(DeckMigration.migrate(v2), same(v2));
    });

    test('adds the default slide size', () {
      final migrated =
          DeckMigration.migrate(DeckManifest.fromJson(legacyManifest()));
      final deck = Presentation.fromJson(migrated.presentationJson);

      expect(deck.slideSize, const SlideSize());
      expect(deck.theme, isNull);
    });

    test('shapes gain a legacy geometry ref preserving shapeType', () {
      final migrated =
          DeckMigration.migrate(DeckManifest.fromJson(legacyManifest()));
      final deck = Presentation.fromJson(migrated.presentationJson);
      final shape = deck.slides.single.elements
          .whereType<ShapeElement>()
          .firstWhere((element) => element.id == 'shape-1');

      expect(shape.geometry, const GeometryLegacy('triangle'));
      expect(shape.shapeType, 'triangle');
    });

    test('nested group children are migrated too', () {
      final migrated =
          DeckMigration.migrate(DeckManifest.fromJson(legacyManifest()));
      final elements = migrated.presentationJson['slides'][0]['elements'] as List;
      final group = elements.firstWhere((e) => e['type'] == 'group') as Map;
      final child = (group['elements'] as List).single as Map;

      expect(child['geom'], {'k': 'legacy', 'st': 'circle'});
    });

    test('text elements gain a single-run array from the flat fields', () {
      final migrated =
          DeckMigration.migrate(DeckManifest.fromJson(legacyManifest()));
      final deck = Presentation.fromJson(migrated.presentationJson);
      final text = deck.slides.single.elements
          .whereType<TextElement>()
          .single;

      expect(text.runs, hasLength(1));
      expect(text.text, 'Legacy body');
      expect(text.fontSize, 22);
      expect(text.fontFamily, 'Georgia');
      expect(text.fontWeightValue, 600);
      expect(text.isItalic, isTrue);
      expect(text.horizontalAlignment, 'center');
    });

    test('no data is lost: every element survives the upgrade', () {
      final before = legacyManifest();
      final beforeCount =
          (before['presentation']['slides'][0]['elements'] as List).length;

      final migrated = DeckMigration.migrate(DeckManifest.fromJson(before));
      final deck = Presentation.fromJson(migrated.presentationJson);

      expect(deck.slides.single.elements, hasLength(beforeCount));
      expect(deck.title, 'Legacy deck');
      expect(deck.slides.single.notes, 'legacy notes');
      expect(deck.slides.single.backgroundColorHex, '#101014');
    });

    test('legacy keys are retained so a v1 reader still opens the file', () {
      final migrated =
          DeckMigration.migrate(DeckManifest.fromJson(legacyManifest()));
      final elements = migrated.presentationJson['slides'][0]['elements'] as List;
      final text = elements.firstWhere((e) => e['type'] == 'text') as Map;
      final shape = elements.firstWhere((e) => e['type'] == 'shape') as Map;

      expect(text['text'], 'Legacy body');
      expect(text['fontSize'], 22);
      expect(shape['shapeType'], 'triangle');
    });

    test('migration is idempotent', () {
      final once =
          DeckMigration.migratePresentation(legacyManifest()['presentation']);
      final twice = DeckMigration.migratePresentation(once);

      expect(jsonEncode(twice), jsonEncode(once));
    });

    test('detects v2-only element types that a v1 reader would reject', () {
      final withTable = {
        'slides': [
          {
            'elements': [
              {'id': 't', 'type': 'table'},
            ],
          },
        ],
      };
      final withoutTable = legacyManifest()['presentation'];

      expect(DeckMigration.hasV2OnlyContent(withTable), isTrue);
      expect(DeckMigration.hasV2OnlyContent(withoutTable), isFalse);
    });

    test('detects a v2-only type nested inside a group', () {
      final nested = {
        'slides': [
          {
            'elements': [
              {
                'id': 'g',
                'type': 'group',
                'elements': [
                  {'id': 'c', 'type': 'chart'},
                ],
              },
            ],
          },
        ],
      };

      expect(DeckMigration.hasV2OnlyContent(nested), isTrue);
    });
  });

  group('DeckBundleCodec migration on read', () {
    late Directory workspace;

    setUp(() {
      workspace = Directory.systemTemp.createTempSync('slide_migration_');
    });

    tearDown(() {
      if (workspace.existsSync()) workspace.deleteSync(recursive: true);
    });

    String writeBundle(Map<String, dynamic> manifest) {
      final archive = Archive();
      final payload = utf8.encode(jsonEncode(manifest));
      archive.addFile(
        ArchiveFile(DeckBundleCodec.manifestEntryName, payload.length, payload),
      );
      final path = '${workspace.path}/deck.sldeck';
      File(path).writeAsBytesSync(ZipEncoder().encode(archive), flush: true);
      return path;
    }

    test('opening a sldeck-1 bundle yields a migrated v2 model', () async {
      final path = writeBundle(legacyManifest());

      final result = await DeckBundleCodec().readBundle(path);

      expect(result.wasMigrated, isTrue);
      expect(result.migratedFrom, 'sldeck-1');
      expect(result.presentation.slideSize, const SlideSize());
      expect(result.presentation.slides.single.elements, hasLength(3));

      final text =
          result.presentation.slides.single.elements.whereType<TextElement>().single;
      expect(text.runs, hasLength(1));
      expect(text.text, 'Legacy body');
    });

    test('opening a sldeck-2 bundle reports no migration', () async {
      final path = writeBundle({
        ...legacyManifest(),
        'formatVersion': 'sldeck-2',
      });

      final result = await DeckBundleCodec().readBundle(path);

      expect(result.wasMigrated, isFalse);
      expect(result.migratedFrom, isNull);
    });

    test('a future format version surfaces as a DeckLoadException', () async {
      final path = writeBundle({
        ...legacyManifest(),
        'formatVersion': 'sldeck-42',
      });

      await expectLater(
        DeckBundleCodec().readBundle(path),
        throwsA(
          isA<DeckLoadException>().having(
            (error) => error.message,
            'message',
            contains('newer version of Slide'),
          ),
        ),
      );
    });

    test('a save round-trip through v2 preserves the migrated content',
        () async {
      final path = writeBundle(legacyManifest());
      final loaded = await DeckBundleCodec().readBundle(path);

      final resavedPath = '${workspace.path}/resaved.sldeck';
      await DeckBundleCodec().writeBundle(
        loaded.presentation,
        resavedPath,
        mode: DeckSaveMode.light,
      );

      final reloaded = await DeckBundleCodec().readBundle(resavedPath);

      expect(reloaded.wasMigrated, isFalse);
      expect(reloaded.presentation.slides.single.elements, hasLength(3));
      final text = reloaded.presentation.slides.single.elements
          .whereType<TextElement>()
          .single;
      expect(text.text, 'Legacy body');
      expect(text.fontSize, 22);
      final shape = reloaded.presentation.slides.single.elements
          .whereType<ShapeElement>()
          .firstWhere((element) => element.id == 'shape-1');
      expect(shape.geometry, const GeometryLegacy('triangle'));
    });
  });
}
