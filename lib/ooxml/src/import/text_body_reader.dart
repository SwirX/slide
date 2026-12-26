import 'package:slide/document/models/text/autofit_config.dart';
import 'package:slide/document/models/text/bullet_config.dart';
import 'package:slide/document/models/text/paragraph_style.dart';
import 'package:slide/document/models/text/run_style.dart';
import 'package:slide/document/models/text/text_run.dart';
import 'package:slide/ooxml/src/import/import_result.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';
import 'package:slide/ooxml/src/theme/theme_resolver.dart';
import 'package:slide/ooxml/src/units/unit_converter.dart';
import 'package:xml/xml.dart';

/// Reads an OOXML `p:txBody` into the model's rich-text representation.
///
/// A text body is paragraphs of runs. The model carries one flat run list plus
/// one paragraph style, so multi-paragraph bodies are flattened with newline
/// separators and the first paragraph's style wins for the block. This is a
/// deliberate limitation the model records: full per-paragraph styling is a
/// later expansion, and multi-paragraph fidelity beyond text and newlines is
/// reported as degraded.
class TextBodyReader {
  const TextBodyReader(this._theme);

  final ThemeResolver _theme;

  /// The parsed result: runs, the block paragraph style, and autofit.
  TextBodyResult read(
    XmlElement txBody, {
    required ImportReport report,
    String? elementId,
  }) {
    final paragraphs = txBody.childrenNamed('p').toList();
    final runs = <TextRun>[];
    ParagraphStyle? blockStyle;

    for (var index = 0; index < paragraphs.length; index++) {
      final paragraph = paragraphs[index];
      if (index > 0) {
        // Paragraph break, since the model holds one run list. Carries the
        // trailing run's style so the newline does not reset formatting.
        final priorStyle = runs.isNotEmpty ? runs.last.style : const RunStyle();
        runs.add(TextRun(text: '\n', style: priorStyle));
      }

      final paragraphStyle = _readParagraphStyle(paragraph);
      blockStyle ??= paragraphStyle;

      final paragraphRuns = _readParagraphRuns(paragraph);
      runs.addAll(paragraphRuns);

      if (index > 0 && paragraphStyle != blockStyle) {
        report.degraded(
          'text.paragraph.perParagraphStyle',
          'paragraph ${index + 1} has its own styling; the model applies the '
              'first paragraph style to the whole block',
          elementId: elementId,
        );
      }
    }

    return TextBodyResult(
      runs: runs.isEmpty ? const [TextRun(text: '')] : TextRun.coalesce(runs),
      paragraphStyle: blockStyle ?? const ParagraphStyle(),
      autofit: _readAutofit(txBody),
      verticalAlignment: _readVerticalAnchor(txBody),
    );
  }

  List<TextRun> _readParagraphRuns(XmlElement paragraph) {
    final runs = <TextRun>[];
    // Paragraph default run properties, inherited by runs that omit their own.
    final defaultProps = paragraph.childNamed('pPr')?.childNamed('defRPr');

    for (final child in paragraph.childElements) {
      switch (child.name.local) {
        case 'r':
          final text = child.childNamed('t')?.innerText ?? '';
          runs.add(TextRun(
            text: text,
            style: _readRunStyle(child.childNamed('rPr'), defaultProps),
          ));
        case 'br':
          // A line break within a paragraph is a newline in the flat model.
          runs.add(TextRun(
            text: '\n',
            style: runs.isNotEmpty ? runs.last.style : const RunStyle(),
          ));
        case 'fld':
          // A field (slide number, date) contributes its cached text.
          final text = child.childNamed('t')?.innerText ?? '';
          if (text.isNotEmpty) {
            runs.add(TextRun(
              text: text,
              style: _readRunStyle(child.childNamed('rPr'), defaultProps),
            ));
          }
      }
    }
    return runs;
  }

  RunStyle _readRunStyle(XmlElement? rPr, XmlElement? defaults) {
    // Read the run's own properties, then fill gaps from the paragraph default.
    final size = _fontSize(rPr) ?? _fontSize(defaults) ?? 16;
    final bold = _flag(rPr, 'b') ?? _flag(defaults, 'b') ?? false;
    final italic = _flag(rPr, 'i') ?? _flag(defaults, 'i') ?? false;
    final underline = _underline(rPr) ?? _underline(defaults) ?? false;
    final strike = _strike(rPr) ?? _strike(defaults) ?? false;
    final color = _runColor(rPr) ?? _runColor(defaults);
    final latin = _latinFont(rPr) ?? _latinFont(defaults);

    return RunStyle(
      fontSize: size,
      fontFamily: latin ?? 'Inter',
      fontWeight: bold ? 700 : 400,
      italic: italic,
      underline: underline,
      strikethrough: strike,
      colorHex: color,
      latinFont: latin,
    );
  }

  int? _fontSize(XmlElement? props) {
    final raw = props?.attr('sz');
    if (raw == null) return null;
    final hundredths = int.tryParse(raw);
    if (hundredths == null) return null;
    return UnitConverter.fontSizeToPoints(hundredths).round();
  }

  bool? _flag(XmlElement? props, String name) {
    final raw = props?.attr(name);
    if (raw == null) return null;
    return raw == '1' || raw == 'true';
  }

  bool? _underline(XmlElement? props) {
    final u = props?.attr('u');
    if (u == null) return null;
    return u != 'none';
  }

  bool? _strike(XmlElement? props) {
    final s = props?.attr('strike');
    if (s == null) return null;
    return s != 'noStrike';
  }

  String? _runColor(XmlElement? props) {
    final fill = props?.childNamed('solidFill');
    if (fill == null) return null;
    return _theme.resolveColorContainer(fill);
  }

  String? _latinFont(XmlElement? props) {
    final face = props?.childNamed('latin')?.attr('typeface');
    return (face == null || face.isEmpty) ? null : face;
  }

  ParagraphStyle _readParagraphStyle(XmlElement paragraph) {
    final pPr = paragraph.childNamed('pPr');
    if (pPr == null) return const ParagraphStyle();

    final align = switch (pPr.attr('algn')) {
      'ctr' => ParagraphStyle.alignCenter,
      'r' => ParagraphStyle.alignRight,
      'just' || 'dist' || 'thaiDist' => ParagraphStyle.alignJustify,
      _ => ParagraphStyle.alignLeft,
    };

    final level = int.tryParse(pPr.attr('lvl') ?? '0') ?? 0;

    return ParagraphStyle(
      align: align,
      level: level.clamp(0, ParagraphStyle.maxLevel),
      bullet: _readBullet(pPr),
      lineSpacing: _readLineSpacing(pPr),
      spaceBefore: _readSpacing(pPr, 'spcBef'),
      spaceAfter: _readSpacing(pPr, 'spcAft'),
    );
  }

  BulletConfig? _readBullet(XmlElement pPr) {
    if (pPr.childNamed('buNone') != null) {
      return const BulletConfig.suppressed();
    }
    final autoNum = pPr.childNamed('buAutoNum');
    if (autoNum != null) {
      return BulletConfig.autoNumber(
        scheme: autoNum.attr('type') ?? 'arabicPeriod',
        start: int.tryParse(autoNum.attr('startAt') ?? '1') ?? 1,
      );
    }
    final buChar = pPr.childNamed('buChar');
    if (buChar != null) {
      return BulletConfig.character(buChar.attr('char') ?? '\u2022');
    }
    return null;
  }

  double? _readLineSpacing(XmlElement pPr) {
    final lnSpc = pPr.childNamed('lnSpc');
    if (lnSpc == null) return null;
    final pct = lnSpc.childNamed('spcPct');
    if (pct != null) {
      return (int.tryParse(pct.attr('val') ?? '') ?? 100000) / 100000;
    }
    // A points-based spacing cannot map to a multiplier without the run size;
    // the reader leaves it null and lets the renderer use single spacing.
    return null;
  }

  double? _readSpacing(XmlElement pPr, String name) {
    final node = pPr.childNamed(name)?.childNamed('spcPts');
    if (node == null) return null;
    // spcPts val is in hundredths of a point; convert to logical px.
    final points = (int.tryParse(node.attr('val') ?? '') ?? 0) / 100;
    return UnitConverter.emuToPx(UnitConverter.pointsToEmu(points));
  }

  AutofitConfig _readAutofit(XmlElement txBody) {
    final bodyPr = txBody.childNamed('bodyPr');
    if (bodyPr == null) return const AutofitConfig();

    if (bodyPr.childNamed('spAutoFit') != null) {
      return const AutofitConfig(mode: AutofitConfig.modeAutoSize);
    }
    final norm = bodyPr.childNamed('normAutofit');
    if (norm != null) {
      return AutofitConfig(
        mode: AutofitConfig.modeShrink,
        fontScale: (int.tryParse(norm.attr('fontScale') ?? '100000') ?? 100000) /
            100000,
        lineSpacingReduction:
            (100000 - (int.tryParse(norm.attr('lnSpcReduction') ?? '0') ?? 0)) /
                100000,
      );
    }
    return const AutofitConfig();
  }

  String _readVerticalAnchor(XmlElement txBody) {
    final anchor = txBody.childNamed('bodyPr')?.attr('anchor');
    return switch (anchor) {
      'ctr' => 'middle',
      'b' => 'bottom',
      _ => 'top',
    };
  }
}

/// The pieces a text body contributes to a TextElement.
class TextBodyResult {
  const TextBodyResult({
    required this.runs,
    required this.paragraphStyle,
    required this.autofit,
    required this.verticalAlignment,
  });

  final List<TextRun> runs;
  final ParagraphStyle paragraphStyle;
  final AutofitConfig autofit;
  final String verticalAlignment;

  String get plainText => TextRun.joinText(runs);
}
