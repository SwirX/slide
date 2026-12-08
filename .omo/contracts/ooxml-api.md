# OOXML Engine API — Contract Specification

Status: FROZEN (Wave 0). Signatures fixed here; implementations land in Wave 2 (T18-T31).
Compilable stubs live in `lib/ooxml/src/contracts.dart` and throw `UnimplementedError`.

Package layout (created in Wave 2):

```
lib/ooxml/
  src/
    contracts.dart          this contract as compilable stubs
    package/                PptxPackage, ContentTypes, PartRels
    units/                  UnitConverter
    theme/                  ThemeResolver, PlaceholderChain
    geometry/               GeometryMapper, preset tables
    import/                 PptxImporter and per-feature readers
    export/                 PptxExporter and per-feature writers
    animation/              TimingCompiler, TransitionMapper
```

Zip handling reuses the `archive` package idiom already established in
`lib/core/services/deck_bundle_codec.dart`. No new zip dependency.

---

## 1. Units

OOXML measurement facts this engine relies on:

| Quantity | OOXML unit | Conversion |
|---|---|---|
| Length | EMU (English Metric Unit) | 914400 EMU per inch; 12700 EMU per point |
| Rotation | 60000ths of a degree | `deg = rot / 60000` |
| Alpha | 1000ths of a percent | `alpha = val / 100000` |
| Percentage | 1000ths of a percent | `pct = val / 100000` |

Stage space is logical pixels at 96 DPI, so `pxPerInch = 96` and
`emuPerPx = 914400 / 96 = 9525`.

```dart
class UnitConverter {
  static const int emuPerInch = 914400;
  static const int emuPerPoint = 12700;
  static const double pxPerInch = 96;
  static const int rotPerDegree = 60000;
  static const int alphaPerUnit = 100000;
  static const int pctPerUnit = 100000;

  static double emuToPx(num emu);
  static int pxToEmu(num px);
  static double emuToPoints(num emu);
  static int pointsToEmu(num points);
  static double rotToDeg(num rot);
  static int degToRot(num deg);
  static double alphaToDouble(num alpha);
  static int doubleToAlpha(num value);
  static double pctToDouble(num pct);
  static int doubleToPct(num value);
}
```

Rounding rule: `pxToEmu` rounds to nearest integer. A round-trip of any px value expressible in
whole EMU is exact, which is what the round-trip gate's plus-or-minus 1 px tolerance is measured
against.

---

## 2. Package layer

```dart
class PptxPackage {
  static PptxPackage open(Uint8List bytes);

  ContentTypes get contentTypes;

  List<String> listParts();
  bool hasPart(String partName);
  Uint8List readPart(String partName);
  String readPartAsString(String partName);
  PartRels rels(String partName);

  String get presentationPartName;
  List<String> slidePartNames();
  String? slideLayoutFor(String slidePartName);
  String? slideMasterFor(String layoutPartName);
  String? notesSlideFor(String slidePartName);
  String? themePartName();

  void dispose();
}
```

`open` throws `PptxFormatException` when the zip is unreadable, when
`[Content_Types].xml` is absent, or when the package is encrypted. It never returns an empty
presentation, so a corrupt file cannot masquerade as a blank deck.

`slidePartNames` returns parts in `p:sldIdLst` order, not zip order, because zip order is not
presentation order.

```dart
class ContentTypes {
  static ContentTypes parse(String xml);

  String? overrideFor(String partName);
  String? defaultFor(String extension);
  String contentTypeOf(String partName);
  List<String> partsWithContentType(String contentType);
}

class PartRels {
  static PartRels parse(String xml, {required String ownerPartName});

  String? targetOf(String relationshipId);
  String? absoluteTargetOf(String relationshipId);
  String? typeOf(String relationshipId);
  List<String> idsWithType(String relationshipType);
  bool isExternal(String relationshipId);
}
```

`absoluteTargetOf` resolves the relative target against the owning part's directory, which is the
step that makes `../media/image1.png` usable as a package part name.

```dart
class PptxFormatException implements Exception {
  final String message;
  final String? partName;
  const PptxFormatException(this.message, {this.partName});
}
```

---

## 3. Theme and placeholder inheritance

```dart
class ThemeResolver {
  static ThemeResolver fromPart(PptxPackage package, String themePartName);
  static ThemeResolver empty();

  ThemeSlots get slots;

  String resolveColor(XmlElement colorContainer, {String? fallbackHex});
  String resolveSchemeColor(String schemeSlot);
  String resolveFont(String fontRef);
  double resolveAlpha(XmlElement colorContainer);
}
```

`resolveColor` accepts any OOXML color container (`a:solidFill`, `a:fgClr`, `a:gs`) and handles
`srgbClr`, `schemeClr`, `sysClr`, `prstClr`, and `scrgbClr`, applying the child transforms
`lumMod`, `lumOff`, `shade`, `tint`, `alpha`, and `satMod` in document order.

```dart
class PlaceholderChain {
  static PlaceholderChain build(
    PptxPackage package, {
    required String slidePartName,
    String? layoutPartName,
    String? masterPartName,
  });

  PlaceholderSpec? lookup(PlaceholderType type, {int? idx});
  PlaceholderSpec? lookupByIdx(int idx);
  List<PlaceholderSpec> all();
}

class PlaceholderSpec {
  final PlaceholderType type;
  final int? idx;
  final List<double>? boundingBox;
  final double? rotation;
  final RunStyle? defaultRunStyle;
  final ParagraphStyle? defaultParagraphStyle;
  final FillModel? defaultFill;
  final String sourcePartName;
}
```

Resolution order is slide, then layout, then master; the first non-null wins per property, not per
placeholder. `sourcePartName` records which part supplied the winning value so the fidelity report
can explain an unexpected position.

---

## 4. Geometry

```dart
class GeometryMapper {
  static const int presetCount = 187;

  static bool isKnownPreset(String prstGeomId);
  static List<String> knownPresets();

  static GeometryRef fromPreset(String prstGeomId, Map<String, double> adjustValues);
  static GeometryRef fromCustom(XmlElement custGeom);

  static List<PathOp> presetToPath(
    String prstGeomId,
    Map<String, double> adjustValues,
  );

  static String? presetIdForLegacyShape(String legacyShapeType);
}
```

`fromPreset` returns `GeometryPreset` for known ids and `GeometryPreset('rect')` plus an import
warning for unknown ids. `presetToPath` is what the painter calls; it evaluates the preset's
guide formulas with the supplied adjust values and emits normalized 0.0-1.0 path ops.

`fromCustom` converts `a:custGeom` path verbs. `a:arcTo` and `a:quadBezTo` are approximated with
cubics because `PathOp` has no arc or quadratic variant; the approximation error is below 0.5 px at
stage scale, inside the round-trip tolerance.

---

## 5. Import

```dart
class ImportOptions {
  final FallbackStrategy chartFallback;
  final FallbackStrategy smartArtFallback;
  final FallbackStrategy oleFallback;
  final bool importAnimations;
  final bool importNotes;
  final bool dedupeAssetsBySha1;
  final int maxImagePixels;

  const ImportOptions({
    this.chartFallback = FallbackStrategy.renderAsImage,
    this.smartArtFallback = FallbackStrategy.groupShapes,
    this.oleFallback = FallbackStrategy.renderAsImage,
    this.importAnimations = true,
    this.importNotes = true,
    this.dedupeAssetsBySha1 = true,
    this.maxImagePixels = 16000000,
  });
}

enum ImportSeverity { info, degraded, dropped }

class ImportWarning {
  final String feature;
  final ImportSeverity severity;
  final String message;
  final int? slideIndex;
  final String? elementId;
  final FallbackStrategy? appliedFallback;
}

class ImportResult {
  final Presentation presentation;
  final List<DeckAsset> assets;
  final List<ImportWarning> warnings;
  final Map<String, dynamic> fidelityReport;

  int get droppedCount;
  int get degradedCount;
  bool get isLossless;
}

class PptxImporter {
  const PptxImporter({ImportOptions options});

  Future<ImportResult> import(Uint8List bytes);
  Future<ImportResult> importFile(String path);
}
```

`fidelityReport` is the JSON written to `docs/import-fidelity-report.md` by T51. Shape:

```json
{
  "sourceSha256": "…",
  "slideCount": 12,
  "elementCount": 231,
  "featuresSeen": ["text.runs", "table.merges", "chart.bar"],
  "featuresLost": [{"feature": "effect.glow", "count": 3, "fallback": "drop"}],
  "warningsBySeverity": {"info": 4, "degraded": 7, "dropped": 3}
}
```

A feature that is silently dropped is a contract violation: every drop appends an `ImportWarning`
with `severity: dropped`.

---

## 6. Export

```dart
class ExportOptions {
  final bool exportAnimations;
  final bool exportNotes;
  final bool embedFonts;
  final String producer;

  const ExportOptions({
    this.exportAnimations = true,
    this.exportNotes = true,
    this.embedFonts = false,
    this.producer = 'Slide',
  });
}

class ExportResult {
  final Uint8List bytes;
  final List<ImportWarning> warnings;
}

class PptxExporter {
  const PptxExporter({ExportOptions options});

  Future<ExportResult> export(Presentation deck, {List<DeckAsset> assets});
  Future<void> exportToFile(Presentation deck, String path, {List<DeckAsset> assets});
}
```

The exporter writes a minimal but valid package: `[Content_Types].xml`, `_rels/.rels`,
`ppt/presentation.xml`, one `ppt/slideMasters/slideMaster1.xml`, one
`ppt/slideLayouts/slideLayout1.xml` (blank layout), `ppt/theme/theme1.xml` from
`Presentation.theme` or a default, one slide part per slide, notes parts when notes are non-empty,
and media parts for referenced assets.

Reusing `ImportWarning` for export is deliberate: an element the exporter cannot represent is the
same class of event as an import loss and belongs in the same report.

---

## 7. Animation timing

```dart
class TimingCompiler {
  static List<ElementAnimation> timingTreeToKeyframes(
    XmlElement timingElement, {
    required Map<String, String> shapeIdToElementId,
    required List<ImportWarning> warnings,
  });

  static XmlElement keyframesToTimingTree(
    List<ElementAnimation> animations, {
    required Map<String, String> elementIdToShapeId,
    required List<ImportWarning> warnings,
  });

  static AnimationTrigger triggerFromNodeType(String nodeType);
  static String nodeTypeFromTrigger(AnimationTrigger trigger);
  static String? presetIdForEffect(int presetClass, int presetId);
}
```

Mapping rules:

| OOXML | Model |
|---|---|
| `p:par` root child of `p:tnLst` | one animation sequence |
| `p:cTn@nodeType="clickEffect"` | `AnimationTrigger.onClick` |
| `p:cTn@nodeType="withEffect"` | `AnimationTrigger.withPrevious` |
| `p:cTn@nodeType="afterEffect"` | `AnimationTrigger.afterPrevious` |
| `p:cTn@nodeType="mainSequence"` first child | `AnimationTrigger.onSlideStart` |
| `p:cTn@dur` | `ElementAnimation.durationMs` |
| `p:cond@delay` | `ElementAnimation.delayMs` |
| `p:animEffect`, `p:anim`, `p:animScale`, `p:animRot` | `AnimationTrack` plus `Keyframe` list |
| `p:spTgt@spid` | resolved through `shapeIdToElementId` |

An effect id with no mapping becomes a fade of the same duration and appends a `degraded` warning
naming the original preset class and id, so the fidelity report can list exactly which effects were
approximated.

---

## 8. Transitions

```dart
class TransitionMapper {
  static TransitionField fromXml(XmlElement transitionElement, List<ImportWarning> warnings);
  static XmlElement? toXml(TransitionField transition);

  static TransitionType typeFromTagName(String localName);
  static String? tagNameFromType(TransitionType type);
}
```

| OOXML element | TransitionType |
|---|---|
| `p:fade` | fade |
| `p:wipe` | wipe |
| `p:push` | push |
| `p:cover` | cover |
| `p:pull`, `p:reveal` | reveal |
| `p14:morph` | morph |
| absent | none |

`p:transition@dur` maps to `durationMs`, defaulting to 500 when absent. `@dir` maps to
`direction` verbatim. Any other transition element becomes `fade` with the original duration plus a
`degraded` warning.

---

## 9. XML dependency

The engine needs a namespace-aware XML parser. `package:xml` is already in the dependency tree
transitively at 6.6.1 (surfaced by `flutter pub outdated`); Wave 2 promotes it to a direct
dependency pinned to `^6.6.1`. The contract references `XmlElement` from that package. Wave 0
stubs use `Object` in those positions to avoid adding the direct dependency before the wave that
needs it, and the stub file documents each substitution inline.
