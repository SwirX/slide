import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/text/autofit_config.dart';
import 'package:slide/document/models/text/paragraph_style.dart';
import 'package:slide/document/models/text/run_style.dart';
import 'package:slide/document/models/text/text_run.dart';

/// A text box.
///
/// Model v2 stores [runs] plus [paragraphStyle] and [autofit]. The nine legacy
/// fields survive as getters that read the first run, and the legacy constructor
/// survives as [TextElement.plain], so every existing call site and every
/// `sldeck-1` file keeps working.
class TextElement extends Element {
  final List<TextRun> runs;
  final ParagraphStyle paragraphStyle;
  final AutofitConfig autofit;
  final String verticalAlignment;

  TextElement({
    required super.id,
    required this.runs,
    this.paragraphStyle = const ParagraphStyle(),
    this.autofit = const AutofitConfig(),
    this.verticalAlignment = 'top',
    super.boundingBox = const [50, 50, 200, 50],
    super.rotation = 0,
    super.cornerRadius = 0,
    super.opacity = 1.0,
    super.fillColorHex = '#FFFFFF',
    super.strokeColorHex,
    super.strokeWidth = 0.0,
    super.name,
    super.anchorX = 0.5,
    super.anchorY = 0.5,
    super.hyperlink,
    super.effect,
    super.fillOverride,
    super.geometry,
  }) : super(type: ElementType.text);

  /// The pre-v2 constructor signature, wrapping its arguments into one run.
  ///
  /// Kept so existing call sites compile untouched; new code should build runs.
  TextElement.plain({
    required String id,
    required String text,
    int fontSize = 16,
    String fontFamily = 'Inter',
    int fontWeightValue = 400,
    bool isItalic = false,
    bool isUnderline = false,
    bool isStrikethrough = false,
    String horizontalAlignment = 'left',
    String verticalAlignment = 'top',
    List<double> boundingBox = const [50, 50, 200, 50],
    double rotation = 0,
    double cornerRadius = 0,
    double opacity = 1.0,
    String fillColorHex = '#FFFFFF',
    String? strokeColorHex,
    double strokeWidth = 0.0,
    String? name,
    double anchorX = 0.5,
    double anchorY = 0.5,
  }) : this(
          id: id,
          runs: [
            TextRun(
              text: text,
              style: RunStyle(
                fontSize: fontSize,
                fontFamily: fontFamily,
                fontWeight: fontWeightValue,
                italic: isItalic,
                underline: isUnderline,
                strikethrough: isStrikethrough,
              ),
            ),
          ],
          paragraphStyle: ParagraphStyle(align: horizontalAlignment),
          verticalAlignment: verticalAlignment,
          boundingBox: boundingBox,
          rotation: rotation,
          cornerRadius: cornerRadius,
          opacity: opacity,
          fillColorHex: fillColorHex,
          strokeColorHex: strokeColorHex,
          strokeWidth: strokeWidth,
          name: name,
          anchorX: anchorX,
          anchorY: anchorY,
        );

  /// Style of the first run, or defaults when the element has no runs.
  RunStyle get primaryStyle =>
      runs.isEmpty ? const RunStyle() : runs.first.style;

  String get text => TextRun.joinText(runs);

  int get fontSize => primaryStyle.fontSize;

  String get fontFamily => primaryStyle.fontFamily;

  int get fontWeightValue => primaryStyle.fontWeight;

  bool get isItalic => primaryStyle.italic;

  bool get isUnderline => primaryStyle.underline;

  bool get isStrikethrough => primaryStyle.strikethrough;

  String get horizontalAlignment => paragraphStyle.align;

  /// True when the runs do not all share one style, which is what the inspector
  /// checks before showing a single-value typography control.
  bool get hasMixedStyles {
    if (runs.length < 2) return false;
    final first = runs.first.style;
    return runs.skip(1).any((run) => run.style != first);
  }

  /// Font size after autofit shrinking, which is what the painter should use.
  double get effectiveFontSize => autofit.scaledFontSize(fontSize);

  /// Applies [transform] to every run's style.
  ///
  /// This is the documented behaviour of a typography change with no selection:
  /// "select all, then change".
  TextElement mapRunStyles(RunStyle Function(RunStyle) transform) => copyWith(
        runs: TextRun.coalesce([
          for (final run in runs) run.copyWith(style: transform(run.style)),
        ]),
      );

  TextElement copyWith({
    List<TextRun>? runs,
    ParagraphStyle? paragraphStyle,
    AutofitConfig? autofit,
    String? text,
    int? fontSize,
    String? fontFamily,
    int? fontWeightValue,
    bool? isItalic,
    bool? isUnderline,
    bool? isStrikethrough,
    String? horizontalAlignment,
    String? verticalAlignment,
    List<double>? boundingBox,
    double? rotation,
    double? cornerRadius,
    double? opacity,
    String? fillColorHex,
    String? strokeColorHex,
    double? strokeWidth,
    double? anchorX,
    double? anchorY,
    String? name,
    String? hyperlink,
  }) {
    // A legacy `text` replacement collapses to a single run carrying the
    // current primary style: there is no way to redistribute new text across
    // old run boundaries.
    var nextRuns = runs ?? this.runs;
    if (text != null) {
      nextRuns = [TextRun(text: text, style: primaryStyle)];
    }

    final touchesTypography = fontSize != null ||
        fontFamily != null ||
        fontWeightValue != null ||
        isItalic != null ||
        isUnderline != null ||
        isStrikethrough != null;

    if (touchesTypography) {
      nextRuns = TextRun.coalesce([
        for (final run in nextRuns)
          run.copyWith(
            style: run.style.copyWith(
              fontSize: fontSize,
              fontFamily: fontFamily,
              fontWeight: fontWeightValue,
              italic: isItalic,
              underline: isUnderline,
              strikethrough: isStrikethrough,
            ),
          ),
      ]);
    }

    return TextElement(
      id: id,
      runs: nextRuns,
      paragraphStyle: paragraphStyle ??
          (horizontalAlignment != null
              ? this.paragraphStyle.copyWith(align: horizontalAlignment)
              : this.paragraphStyle),
      autofit: autofit ?? this.autofit,
      verticalAlignment: verticalAlignment ?? this.verticalAlignment,
      boundingBox: boundingBox ?? this.boundingBox,
      rotation: rotation ?? this.rotation,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      opacity: opacity ?? this.opacity,
      fillColorHex: fillColorHex ?? this.fillColorHex,
      strokeColorHex: strokeColorHex ?? this.strokeColorHex,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      name: name ?? this.name,
      anchorX: anchorX ?? this.anchorX,
      anchorY: anchorY ?? this.anchorY,
      hyperlink: hyperlink ?? this.hyperlink,
      effect: effect,
      fillOverride: fillOverride,
      geometry: geometry,
    );
  }

  Map<String, dynamic> typographyToJson() {
    return {
      'fontWeightValue': fontWeightValue,
      'isItalic': isItalic,
      'isUnderline': isUnderline,
      'isStrikethrough': isStrikethrough,
      'horizontalAlignment': horizontalAlignment,
      'verticalAlignment': verticalAlignment,
    };
  }

  /// Writes both shapes: the v2 `runs`/`ps`/`af` keys and the flat legacy keys.
  ///
  /// The duplication is deliberate. A `sldeck-1` reader opens a v2 text element
  /// with only rich-run detail missing, rather than failing.
  @override
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'runs': [for (final run in runs) run.toJson()],
      if (paragraphStyle != const ParagraphStyle()) 'ps': paragraphStyle.toJson(),
      if (autofit != const AutofitConfig()) 'af': autofit.toJson(),
      'text': text,
      'fontSize': fontSize,
      'fontFamily': fontFamily,
      ...typographyToJson(),
      'boundingBox': boundingBox,
      'anchorX': anchorX,
      'anchorY': anchorY,
      'rotation': rotation,
      'cornerRadius': cornerRadius,
      'opacity': opacity,
      'fillColorHex': fillColorHex,
      'strokeColorHex': strokeColorHex,
      'strokeWidth': strokeWidth,
      'name': name,
      ...v2FieldsToJson(),
    };
  }

  factory TextElement.fromJson(Map<String, dynamic> json) {
    final v2 = Element.readV2Fields(json);
    final rawRuns = json['runs'];

    // Prefer v2 runs; fall back to the flat legacy fields. A `runs` array that
    // is present but unusable also falls back rather than yielding empty text.
    List<TextRun> runs = const [];
    if (rawRuns is List && rawRuns.isNotEmpty) {
      runs = [
        for (final run in rawRuns)
          if (run is Map) TextRun.fromJson(Map<String, dynamic>.from(run)),
      ];
    }
    if (runs.isEmpty) {
      runs = [
        TextRun(
          text: json['text'] as String? ?? '',
          style: RunStyle(
            fontSize: (json['fontSize'] as num?)?.toInt() ?? 16,
            fontFamily: json['fontFamily'] as String? ?? 'Inter',
            fontWeight: (json['fontWeightValue'] as num?)?.toInt() ?? 400,
            italic: json['isItalic'] as bool? ?? false,
            underline: json['isUnderline'] as bool? ?? false,
            strikethrough: json['isStrikethrough'] as bool? ?? false,
          ),
        ),
      ];
    }

    return TextElement(
      id: json['id'] as String,
      runs: runs,
      paragraphStyle: json['ps'] is Map
          ? ParagraphStyle.fromJson(Map<String, dynamic>.from(json['ps'] as Map))
          : ParagraphStyle(
              align: json['horizontalAlignment'] as String? ?? 'left',
            ),
      autofit: json['af'] is Map
          ? AutofitConfig.fromJson(
              Map<String, dynamic>.from(json['af'] as Map))
          : const AutofitConfig(),
      verticalAlignment: json['verticalAlignment'] as String? ?? 'top',
      boundingBox: Element.readBoundingBox(json['boundingBox'], const [50.0, 50.0, 200.0, 50.0]),
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
      cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 0.0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      fillColorHex: json['fillColorHex'] as String? ?? '#FFFFFF',
      strokeColorHex: json['strokeColorHex'] as String?,
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 0.0,
      anchorX: (json['anchorX'] as num?)?.toDouble() ?? 0.5,
      anchorY: (json['anchorY'] as num?)?.toDouble() ?? 0.5,
      name: json['name'] as String?,
      hyperlink: v2.hyperlink,
      effect: v2.effect,
      fillOverride: v2.fillOverride,
      geometry: v2.geometry,
    );
  }
}
