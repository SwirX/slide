import 'package:slide/document/models/geometry/path_op.dart';

/// How an element's outline is defined.
///
/// Three variants rather than two because pre-v2 decks stored a bare
/// `shapeType` string. Migrating those to [GeometryLegacy] preserves them
/// exactly instead of guessing an OOXML preset id, and lets the existing legacy
/// painters keep handling them.
sealed class GeometryRef {
  const GeometryRef();

  String get kind;

  Map<String, dynamic> toJson();

  static GeometryRef fromJson(Map<String, dynamic> json) =>
      switch (json['k'] as String?) {
        GeometryPreset.kindName => GeometryPreset.fromJson(json),
        GeometryPath.kindName => GeometryPath.fromJson(json),
        GeometryLegacy.kindName => GeometryLegacy.fromJson(json),
        _ => const GeometryPreset(id: GeometryPreset.rectangle),
      };
}

/// One of the OOXML `prstGeom` presets, with its `a:avLst` adjust handles.
class GeometryPreset extends GeometryRef {
  static const String kindName = 'preset';

  /// Fallback for an unrecognised preset id.
  static const String rectangle = 'rect';

  final String id;

  /// Adjust-handle values keyed by OOXML guide name (`adj`, `adj1`, `adj2`).
  final Map<String, double> adjustValues;

  const GeometryPreset({required this.id, this.adjustValues = const {}});

  @override
  String get kind => kindName;

  GeometryPreset copyWith({String? id, Map<String, double>? adjustValues}) =>
      GeometryPreset(
        id: id ?? this.id,
        adjustValues: adjustValues ?? this.adjustValues,
      );

  @override
  Map<String, dynamic> toJson() => {
        'k': kindName,
        'id': id,
        if (adjustValues.isNotEmpty) 'adj': adjustValues,
      };

  factory GeometryPreset.fromJson(Map<String, dynamic> json) {
    final rawAdjust = json['adj'];
    return GeometryPreset(
      id: json['id'] as String? ?? rectangle,
      adjustValues: rawAdjust is Map
          ? {
              for (final entry in rawAdjust.entries)
                entry.key.toString():
                    (entry.value as num?)?.toDouble() ?? 0.0,
            }
          : const {},
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GeometryPreset &&
      other.id == id &&
      _adjustEqual(other.adjustValues, adjustValues);

  static bool _adjustEqual(Map<String, double> a, Map<String, double> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(kindName, id, adjustValues.length);
}

/// A freeform outline from OOXML `a:custGeom`.
class GeometryPath extends GeometryRef {
  static const String kindName = 'path';

  final List<PathOp> specs;

  const GeometryPath({this.specs = const []});

  @override
  String get kind => kindName;

  bool get isEmpty => specs.isEmpty;

  @override
  Map<String, dynamic> toJson() => {
        'k': kindName,
        'ops': PathOp.listToJson(specs),
      };

  factory GeometryPath.fromJson(Map<String, dynamic> json) =>
      GeometryPath(specs: PathOp.listFromJson(json['ops'] as List?));

  @override
  bool operator ==(Object other) {
    if (other is! GeometryPath) return false;
    if (other.specs.length != specs.length) return false;
    for (var index = 0; index < specs.length; index++) {
      if (other.specs[index] != specs[index]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(kindName, specs.length);
}

/// A pre-v2 `ShapeElement.shapeType` string, preserved verbatim.
class GeometryLegacy extends GeometryRef {
  static const String kindName = 'legacy';

  final String shapeType;

  const GeometryLegacy(this.shapeType);

  @override
  String get kind => kindName;

  @override
  Map<String, dynamic> toJson() => {'k': kindName, 'st': shapeType};

  factory GeometryLegacy.fromJson(Map<String, dynamic> json) =>
      GeometryLegacy(json['st'] as String? ?? 'rect');

  @override
  bool operator ==(Object other) =>
      other is GeometryLegacy && other.shapeType == shapeType;

  @override
  int get hashCode => Object.hash(kindName, shapeType);
}

/// Maps the legacy `shapeType` vocabulary onto OOXML preset ids.
///
/// Kept beside [GeometryLegacy] rather than inside the OOXML engine because the
/// model layer needs it for migration, and the engine imports the model.
class LegacyShapeMapping {
  const LegacyShapeMapping._();

  static const Map<String, String> toPresetId = {
    'rect': 'rect',
    'rectangle': 'rect',
    'roundRect': 'roundRect',
    'circle': 'ellipse',
    'ellipse': 'ellipse',
    'oval': 'ellipse',
    'triangle': 'triangle',
    'star': 'star5',
    'line': 'line',
    'arrow': 'rightArrow',
  };

  static String? presetFor(String legacyShapeType) =>
      toPresetId[legacyShapeType] ??
      toPresetId[legacyShapeType.toLowerCase()];

  /// Legacy types the painter draws as open strokes rather than closed shapes.
  static const Set<String> openShapes = {'line', 'arrow'};

  static bool isOpen(String legacyShapeType) =>
      openShapes.contains(legacyShapeType.toLowerCase());
}
