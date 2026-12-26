import 'package:slide/document/models/deck/transition_field.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/ooxml/src/export/element_writer.dart';
import 'package:slide/ooxml/src/export/sp_pr_writer.dart';
import 'package:slide/ooxml/src/export/xml_writer.dart';
import 'package:slide/ooxml/src/import/import_result.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';

/// Builds the slide part XML for [slide].
String slideXml(
  Slide slide,
  int index,
  SlideRelContext ctx,
  List<ImportWarning> warnings,
) {
  final childrenElements = <String>[];
  for (final element in slide.elements) {
    final xml = writeElement(element, ctx, warnings);
    if (xml.isNotEmpty) childrenElements.add(xml);
  }

  final bgXml = _bg(slide.backgroundColorHex);
  final transitionXml = _transition(slide.transition);

  final sldXml = el('p:sld', attrs: {
    'xmlns:a': Ooxml.drawingml,
    'xmlns:p': Ooxml.presentationml,
    'xmlns:r': Ooxml.officeDocumentRelationships,
  }, children: [
    el('p:cSld', children: [
      bgXml,
      el('p:spTree', children: [
        '<p:nvGrpSpPr>'
            '<p:cNvPr id="1" name=""/>'
            '<p:cNvGrpSpPr/>'
            '<p:nvPr/>'
            '</p:nvGrpSpPr>',
        '<p:grpSpPr/>',
        ...childrenElements,
      ]),
    ]),
    '<p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr>',
    if (transitionXml.isNotEmpty) transitionXml,
  ]);
  return xmlHeader() + sldXml;
}

String _bg(String colorHex) {
  if (colorHex == '#FFFFFF' || colorHex.isEmpty) return '';
  return el('p:bg', children: [
    el('p:bgPr', children: [
      solidFillXml(colorHex),
    ]),
  ]);
}

String _transition(TransitionField transition) {
  if (transition.isNone) return '';
  final tag = transition.type.ooxmlTagName;
  if (tag == null) return '';
  final attrs = {
    'advClick': '1',
    'dur': transition.durationMs.toString(),
  };
  return el('p:transition', attrs: attrs, children: [
    '<p:$tag/>',
  ]);
}

/// Builds the `p:notes` part XML (speaker notes).
String notesXml(Slide slide) {
  final text = slide.notes.trim();
  final bodyBody = text.isEmpty
      ? '<a:endParaRPr lang="en-US"/>'
      : '<a:r><a:endParaRPr lang="en-US"/>'
          '<a:rPr lang="en-US"/><a:t>${esc(text)}</a:t></a:r>';

  final bodyTxBody = el('p:txBody', children: [
    '<a:bodyPr/>',
    '<a:lstStyle/>',
    '<a:p>$bodyBody</a:p>',
  ]);

  return xmlHeader() + el('p:notes', attrs: {
    'xmlns:a': Ooxml.drawingml,
    'xmlns:p': Ooxml.presentationml,
    'xmlns:r': Ooxml.officeDocumentRelationships,
  }, children: [
    el('p:cSld', children: [
      el('p:spTree', children: [
        '<p:nvGrpSpPr>'
            '<p:cNvPr id="1" name=""/>'
            '<p:cNvGrpSpPr/>'
            '<p:nvPr/>'
            '</p:nvGrpSpPr>',
        '<p:grpSpPr/>',
        el('p:sp', children: [
          el('p:nvSpPr', children: [
            '<p:cNvPr id="2" name="Notes Placeholder 1"/>',
            el('p:cNvSpPr', children: [
              '<a:spLocks noGrp="1"/>',
            ]),
            el('p:nvPr', children: [
              '<p:ph type="body" idx="1"/>',
            ]),
          ]),
          el('p:spPr', children: [
            xfrm(box: [0, 0, 540, 720]),
            '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>',
            '<a:noFill/>',
          ]),
          bodyTxBody,
        ]),
      ]),
    ]),
  ]);
}
