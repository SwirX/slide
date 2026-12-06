import 'dart:convert';

/// Deterministic, comparable JSON projection of a serialized deck.
///
/// Operates on the decoded `sldeck.json` map rather than on model objects so
/// the golden tool runs as a plain Dart CLI; importing the model would pull in
/// `dart:ui` through Flutter and make the tool unusable outside a test host.
///
/// Golden files are reviewed by humans, so the projection is key-sorted,
/// coordinate-rounded, and stripped of fields that change between runs.
class GoldenSnapshot {
  const GoldenSnapshot._();

  /// Coordinates are rounded to this many decimals so a sub-pixel float
  /// difference does not produce a golden diff.
  static const int coordinatePrecision = 2;

  /// Fields whose values differ between two saves of identical content.
  static const Set<String> volatileKeys = {
    'createdAt',
    'updatedAt',
    'savedAt',
    'savePath',
    'thumbnailPath',
    'thumbnailBytes',
  };

  static Map<String, dynamic> ofManifest(Map<String, dynamic> manifest) {
    final presentation = manifest['presentation'];
    if (presentation is! Map) {
      throw const FormatException('manifest has no presentation object');
    }
    return {
      'formatVersion': manifest['formatVersion'],
      'saveMode': manifest['saveMode'],
      'assetCount': (manifest['assets'] as List?)?.length ?? 0,
      'presentation': ofPresentation(
        Map<String, dynamic>.from(presentation),
      ),
    };
  }

  static Map<String, dynamic> ofPresentation(Map<String, dynamic> deck) {
    final slides = (deck['slides'] as List?) ?? const [];
    return {
      'title': deck['title'],
      'slideCount': slides.length,
      'slides': [
        for (final slide in slides)
          _slide(Map<String, dynamic>.from(slide as Map)),
      ],
    };
  }

  static Map<String, dynamic> _slide(Map<String, dynamic> slide) {
    final elements = (slide['elements'] as List?) ?? const [];
    final animations = (slide['animations'] as List?) ?? const [];
    return {
      'title': slide['title'],
      'backgroundColorHex': slide['backgroundColorHex'],
      'notes': slide['notes'] ?? '',
      'morphTransition': slide['morphTransition'] ?? false,
      'morphDurationMs': slide['morphDurationMs'] ?? 450,
      'animationCount': animations.length,
      'elementCount': elements.length,
      'elements': [
        for (final element in elements)
          normalize(Map<String, dynamic>.from(element as Map))
              as Map<String, dynamic>,
      ],
    };
  }

  /// Sorts keys, rounds doubles and drops volatile fields, recursively.
  static Object? normalize(Object? value) {
    if (value is double) return _round(value);
    if (value is num && value is! int) return _round(value.toDouble());
    if (value is List) {
      return [for (final entry in value) normalize(entry)];
    }
    if (value is Map) {
      final keys = value.keys.map((key) => key.toString()).toList()..sort();
      final projected = <String, dynamic>{};
      for (final key in keys) {
        if (volatileKeys.contains(key)) continue;
        projected[key] = normalize(value[key]);
      }
      return projected;
    }
    return value;
  }

  static double _round(double value) {
    const factor = 100.0;
    return (value * factor).roundToDouble() / factor;
  }

  static String encode(Map<String, dynamic> snapshot) =>
      const JsonEncoder.withIndent('  ').convert(snapshot);
}
