import 'package:slide/document/models/deck/slide_size.dart';
import 'package:slide/document/models/deck_manifest.dart';

/// Upgrades a `sldeck-1` manifest to `sldeck-2` in place, as a pure
/// JSON-to-JSON transform.
///
/// Runs after [DeckManifest.fromJson] and before `Presentation.fromJson`, so the
/// model layer only ever sees v2-shaped input. Every v2 writer also emits the
/// legacy flat keys, which is what makes the upgrade non-destructive: a
/// migrated deck saved back out still opens in a v1 reader unless it gained a
/// v2-only element type.
class DeckMigration {
  const DeckMigration._();

  /// Element types a `sldeck-1` reader would choke on.
  static const Set<String> v2OnlyElementTypes = {'table', 'chart', 'smartArt'};

  static bool needsMigration(String formatVersion) =>
      formatVersion == DeckManifest.legacyFormatVersion;

  /// Returns a migrated copy of [manifest], or [manifest] unchanged when it is
  /// already v2.
  static DeckManifest migrate(DeckManifest manifest) {
    if (!needsMigration(manifest.formatVersion)) return manifest;
    return manifest.copyWith(
      formatVersion: DeckManifest.currentFormatVersion,
      migratedFrom: DeckManifest.legacyFormatVersion,
      presentationJson: migratePresentation(manifest.presentationJson),
    );
  }

  static Map<String, dynamic> migratePresentation(
    Map<String, dynamic> presentation,
  ) {
    final migrated = Map<String, dynamic>.from(presentation);

    migrated['slideSize'] ??= const SlideSize().toJson();

    final slides = migrated['slides'];
    if (slides is List) {
      migrated['slides'] = [
        for (final slide in slides)
          migrateSlide(Map<String, dynamic>.from(slide as Map)),
      ];
    }

    return migrated;
  }

  static Map<String, dynamic> migrateSlide(Map<String, dynamic> slide) {
    final migrated = Map<String, dynamic>.from(slide);

    final elements = migrated['elements'];
    if (elements is List) {
      migrated['elements'] = [
        for (final element in elements)
          migrateElement(Map<String, dynamic>.from(element as Map)),
      ];
    }

    return migrated;
  }

  /// Adds the v2 element keys without removing any legacy key.
  ///
  /// Shapes gain `geom` as a [GeometryLegacy] carrying their original
  /// `shapeType`, which preserves them exactly instead of guessing an OOXML
  /// preset. Text elements gain a single-entry `runs` array built from the flat
  /// typography fields.
  static Map<String, dynamic> migrateElement(Map<String, dynamic> element) {
    final migrated = Map<String, dynamic>.from(element);
    final type = migrated['type'] as String?;

    if (type == 'shape' && migrated['geom'] == null) {
      final shapeType = migrated['shapeType'] as String? ?? 'rect';
      migrated['geom'] = {'k': 'legacy', 'st': shapeType};
    }

    if (type == 'text' && migrated['runs'] == null) {
      migrated['runs'] = [
        {
          't': migrated['text'] as String? ?? '',
          's': {
            'sz': (migrated['fontSize'] as num?)?.toInt() ?? 16,
            'ff': migrated['fontFamily'] as String? ?? 'Inter',
            'fw': (migrated['fontWeightValue'] as num?)?.toInt() ?? 400,
            if (migrated['isItalic'] == true) 'i': true,
            if (migrated['isUnderline'] == true) 'u': true,
            if (migrated['isStrikethrough'] == true) 'st': true,
          },
        },
      ];
      final align = migrated['horizontalAlignment'] as String?;
      if (align != null && align != 'left') {
        migrated['ps'] = {'al': align};
      }
    }

    if (type == 'group') {
      final children = migrated['elements'];
      if (children is List) {
        migrated['elements'] = [
          for (final child in children)
            migrateElement(Map<String, dynamic>.from(child as Map)),
        ];
      }
    }

    return migrated;
  }

  /// Whether saving [presentation] back as `sldeck-1` would lose whole elements.
  static bool hasV2OnlyContent(Map<String, dynamic> presentation) {
    final slides = presentation['slides'];
    if (slides is! List) return false;
    for (final slide in slides) {
      final elements = (slide as Map)['elements'];
      if (elements is! List) continue;
      if (_containsV2Only(elements)) return true;
    }
    return false;
  }

  static bool _containsV2Only(List<dynamic> elements) {
    for (final element in elements) {
      final map = element as Map;
      if (v2OnlyElementTypes.contains(map['type'])) return true;
      final children = map['elements'];
      if (children is List && _containsV2Only(children)) return true;
    }
    return false;
  }
}
