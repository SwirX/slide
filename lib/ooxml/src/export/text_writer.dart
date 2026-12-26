import 'package:slide/document/models/text/autofit_config.dart';
import 'package:slide/document/models/text/bullet_config.dart';
import 'package:slide/document/models/text/paragraph_style.dart';
import 'package:slide/document/models/text/run_style.dart';
import 'package:slide/document/models/text/text_run.dart';
import 'package:slide/ooxml/src/export/xml_writer.dart';

/// Emits `<a:txBody>` from a flat run list and a paragraph style.
///
/// The model keeps one run list with `\n` runs marking paragraph breaks; OOXML
/// wraps each paragraph in `<a:p>`, so the runs are split on newline runs and
/// each paragraph emitted with its own properties and an end-para marker.
String txBody(
  List<TextRun> runs,
  ParagraphStyle style, {
  AutofitConfig autofit = const AutofitConfig(),
  String verticalAlignment = 'top',
}) {
  final anchor = switch (verticalAlignment) {
    'middle' => 'ctr',
    'bottom' => 'b',
    _ => 't',
  };
  final bodyPr = el('a:bodyPr', attrs: {
    'anchor': anchor,
    'wrap': 'none',
  }, children: [
    autofitXml(autofit),
  ]);

  return el('p:txBody', children: [
    bodyPr,
    '<a:lstStyle/>',
    for (final paragraph in _splitParagraphs(runs))
      el('a:p', children: [
        ppr(style),
        for (final run in paragraph) _run(run),
        '<a:endParaRPr lang="en-US"/>',
      ]),
  ]);
}

/// Splits a flat run list on newline runs into paragraph run lists.
List<List<TextRun>> _splitParagraphs(List<TextRun> runs) {
  final paragraphs = <List<TextRun>>[];
  var current = <TextRun>[];
  for (final run in runs) {
    if (run.text == '\n') {
      paragraphs.add(current);
      current = <TextRun>[];
    } else {
      current.add(run);
    }
  }
  paragraphs.add(current);
  return paragraphs;
}

/// `<a:bodyPr>` for a table cell (simpler than a text box).
String cellBodyPr() => '<a:bodyPr wrap="square" lIns="91440" tIns="45720"'
    ' rIns="91440" bIns="45720"/>';

/// The auto-fit children inside `<a:bodyPr>`.
String autofitXml(AutofitConfig autofit) {
  if (autofit.growsShape) return '<a:spAutoFit/>';
  if (autofit.shrinksText) {
    return el('a:normAutofit', attrs: {
      'fontScale': (autofit.fontScale * 100000).round().toString(),
      'lnSpcReduction':
          ((1.0 - autofit.lineSpacingReduction) * 100000).round().toString(),
    });
  }
  return '<a:noAutofit/>';
}

String _run(TextRun run) {
  final attrs = _rpr(run.style);
  return el('a:r', children: [
    el('a:rPr', attrs: attrs),
    elT('a:t', run.text),
  ]);
}

/// Attributes for `<a:rPr>`.
Map<String, String> _rpr(RunStyle style) {
  final map = <String, String>{
    'sz': (style.fontSize * 100).round().toString(),
  };
  if (style.isBold) map['b'] = '1';
  if (style.italic) map['i'] = '1';
  if (style.underline) map['u'] = 'sng';
  if (style.strikethrough) map['strike'] = 'sngStrike';
  return map;
}

/// Emits `<a:rPr>` as a nested element for bullet or end-para run properties.
String rprInline(RunStyle style) => el('a:rPr', attrs: _rpr(style), children: [
      if (style.colorHex != null)
        solidFill(style.colorHex!),
      latinTypeface(style.latinFont ?? style.fontFamily),
    ]);

/// `<a:solidFill>` for inline run properties.
String solidFill(String hex) =>
    '<a:solidFill>${srgbClr(hex)}</a:solidFill>';

/// `<a:latin typeface="..."/>`.
String latinTypeface(String font) =>
    '<a:latin typeface="${esc(font)}"/>';

/// `<a:pPr>` paragraph properties.
String ppr(ParagraphStyle style) {
  final children = <String>[];
  if (style.hasBullet) {
    children.add(_bulletXml(style.bullet!));
  } else {
    children.add('<a:buNone/>');
  }
  return el('a:pPr', attrs: {
    'algn': style.align,
    'lvl': style.level.toString(),
  }, children: [
    if (style.lineSpacing != null)
      el('a:lnSpc', children: [
        el('a:spcPct', attrs: {'val': (style.lineSpacing! * 100000).round().toString()}),
      ]),
    if (style.spaceBefore != null)
      el('a:spcBef', children: [
        el('a:spcPts', attrs: {'val': (style.spaceBefore! * 100).round().toString()}),
      ]),
    if (style.spaceAfter != null)
      el('a:spcAft', children: [
        el('a:spcPts', attrs: {'val': (style.spaceAfter! * 100).round().toString()}),
      ]),
    ...children,
  ]);
}

String _bulletXml(BulletConfig bullet) {
  if (bullet.type == BulletConfig.characterType && bullet.char != null) {
    return el('a:buChar', attrs: {'char': bullet.char!});
  }
  if (bullet.type == BulletConfig.autoNumberType) {
    return el('a:buAutoNum', attrs: {
      if (bullet.numType != null) 'type': bullet.numType!,
    }, children: [
      if (bullet.startAt != null)
        el('a:startAt', attrs: {'val': bullet.startAt.toString()}),
    ]);
  }
  return '<a:buNone/>';
}
