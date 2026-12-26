import 'package:slide/document/models/deck/theme_slots.dart';
import 'package:slide/document/models/deck/slide_size.dart';
import 'package:slide/ooxml/src/export/sp_pr_writer.dart';
import 'package:slide/ooxml/src/export/xml_writer.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';

/// Builds `ppt/theme/theme1.xml` from [ThemeSlots] or defaults.
String themeXml(ThemeSlots? theme) {
  return xmlHeader() + el('a:theme', attrs: {
    'xmlns:a': Ooxml.drawingml,
    'name': 'Slide Theme',
  }, children: [
    _themeElements(theme),
    '<a:objectDefaults/>',
    '<a:extraClrSchemeLst/>',
  ]);
}

String _themeElements(ThemeSlots? theme) {
  return el('a:themeElements', children: [
    _clrScheme(theme),
    _fontScheme(theme),
    _fmtScheme(),
  ]);
}

String _clrScheme(ThemeSlots? theme) {
  String val(String slot, String fallback) =>
      esc(theme?.colorFor(slot) ?? fallback);
  return el('a:clrScheme', attrs: {'name': 'Slide'}, children: [
    el('a:dk1', children: [el('a:sysClr', attrs: {
      'val': 'windowText', 'lastClr': val('dk1', '000000'),
    })]),
    el('a:lt1', children: [el('a:sysClr', attrs: {
      'val': 'window', 'lastClr': val('lt1', 'FFFFFF'),
    })]),
    _srgbSlot('dk2', theme, '1F497D'),
    _srgbSlot('lt2', theme, 'EEECE1'),
    _srgbSlot('accent1', theme, '4472C4'),
    _srgbSlot('accent2', theme, 'C0504D'),
    _srgbSlot('accent3', theme, '9BBB59'),
    _srgbSlot('accent4', theme, '8064A2'),
    _srgbSlot('accent5', theme, '4BACC6'),
    _srgbSlot('accent6', theme, 'F79646'),
    _srgbSlot('hlink', theme, '0000FF'),
    _srgbSlot('folHlink', theme, '800080'),
  ]);
}

String _srgbSlot(String name, ThemeSlots? theme, String fallback) {
  final hex = theme?.colorFor(name) ?? fallback;
  return el('a:$name', children: [srgbClr(hex)]);
}

String _fontScheme(ThemeSlots? theme) {
  final major = esc(theme?.majorFont ?? 'Calibri');
  final minor = esc(theme?.minorFont ?? 'Calibri');
  return el('a:fontScheme', attrs: {'name': 'Slide'}, children: [
    _fontGroup('majorFont', major),
    _fontGroup('minorFont', minor),
  ]);
}

String _fontGroup(String tag, String latin) {
  return el('a:$tag', children: [
    el('a:latin', attrs: {'typeface': latin}),
    '<a:ea typeface=""/>',
    '<a:cs typeface=""/>',
  ]);
}

String _fmtScheme() {
  return el('a:fmtScheme', attrs: {'name': 'Slide'}, children: [
    el('a:fillStyleLst', children: List.generate(3, (_) => '<a:solidFill><a:schemeClr val="phClr"/></a:solidFill>')),
    el('a:lnStyleLst', children: List.generate(3, (i) => el('a:ln', attrs: {
      'w': ((i + 1) * 9525).toString(), 'cap': 'flat', 'cmpd': 'sng', 'algn': 'ctr',
    }, children: ['<a:solidFill><a:schemeClr val="phClr"/></a:solidFill>', '<a:prstDash val="solid"/>']))),
    el('a:effectStyleLst', children: ['<a:effectStyle><a:effectLst><a:outerShdw'
        ' blurRad="57150" dist="19050" dir="5400000" algn="ctr" rotWithShape="0">'
        '<a:srgbClr val="000000"><a:alpha val="63000"/></a:srgbClr>'
        '</a:outerShdw></a:effectLst></a:effectStyle>', '<a:effectStyle/>', '<a:effectStyle/>']),
    el('a:bgFillStyleLst', children: List.generate(3, (_) => '<a:solidFill><a:schemeClr val="phClr"/></a:solidFill>')),
  ]);
}

/// Builds `ppt/slideMasters/slideMaster1.xml`.
String slideMasterXml(SlideSize size) {
  return xmlHeader() + el('p:sldMaster', attrs: {
    'xmlns:a': Ooxml.drawingml,
    'xmlns:p': Ooxml.presentationml,
    'xmlns:r': Ooxml.officeDocumentRelationships,
  }, children: [
    el('p:cSld', children: [
      el('p:bg', children: [
        el('p:bgRef', attrs: {'idx': '1001'}, children: [
          schemeClr('bg1'),
        ]),
      ]),
      el('p:spTree', children: [
        '<p:nvGrpSpPr><p:cNvPr id="1" name=""/>'
            '<p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>',
        '<p:grpSpPr/>',
        // Title placeholder
        el('p:sp', children: [
          '<p:nvSpPr><p:cNvPr id="2" name="Title Placeholder 1"/>'
              '<p:cNvSpPr><a:spLocks noGrp="1"/></p:cNvSpPr>'
              '<p:nvPr><p:ph type="title"/></p:nvPr></p:nvSpPr>',
          el('p:spPr', children: [
            xfrm(box: [48, 29, size.width - 96, 120]),
            '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>',
            solidFillXml('FFFFFF'),
          ]),
          el('p:txBody', children: [
            '<a:bodyPr/><a:lstStyle/>',
            '<a:p><a:endParaRPr lang="en-US"/></a:p>',
          ]),
        ]),
        // Body placeholder
        el('p:sp', children: [
          '<p:nvSpPr><p:cNvPr id="3" name="Body Placeholder 1"/>'
              '<p:cNvSpPr><a:spLocks noGrp="1"/></p:cNvSpPr>'
              '<p:nvPr><p:ph type="body" idx="1"/></p:nvPr></p:nvSpPr>',
          el('p:spPr', children: [
            xfrm(box: [48, 160, size.width - 96, size.height - 189]),
            '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>',
            '<a:noFill/>',
          ]),
          el('p:txBody', children: [
            '<a:bodyPr/><a:lstStyle/>',
            '<a:p><a:endParaRPr lang="en-US"/></a:p>',
          ]),
        ]),
      ]),
    ]),
    el('p:clrMap', attrs: {
      'bg1': 'lt1', 'tx1': 'dk1', 'bg2': 'lt2', 'tx2': 'dk2',
      'accent1': 'accent1', 'accent2': 'accent2', 'accent3': 'accent3',
      'accent4': 'accent4', 'accent5': 'accent5', 'accent6': 'accent6',
      'hlink': 'hlink', 'folHlink': 'folHlink',
    }),
    el('p:sldLayoutIdLst', children: [
      el('p:sldLayoutId', attrs: {
        'id': '2147483649',
        'r:id': 'rId1',
      }),
    ]),
    el('p:txStyles', children: [
      el('p:titleStyle', children: [
        el('a:lvl1pPr', children: [
          el('a:defRPr', attrs: {'sz': '4400', 'kern': '1200'}, children: [
            solidFillXml('111318'),
            '<a:latin typeface="+mj-lt"/>',
          ]),
        ]),
      ]),
      el('p:bodyStyle', children: [
        el('a:lvl1pPr', children: [
          el('a:defRPr', attrs: {'sz': '1800', 'kern': '1200'}, children: [
            solidFillXml('111318'),
            '<a:latin typeface="+mn-lt"/>',
          ]),
        ]),
      ]),
      '<p:otherStyle/>',
    ]),
  ]);
}

/// Builds `ppt/slideLayouts/slideLayout1.xml` (blank layout).
String slideLayoutXml() {
  return xmlHeader() + el('p:sldLayout', attrs: {
    'xmlns:a': Ooxml.drawingml,
    'xmlns:p': Ooxml.presentationml,
    'xmlns:r': Ooxml.officeDocumentRelationships,
    'type': 'blank',
    'preserve': '1',
  }, children: [
    el('p:cSld', children: [
      el('p:spTree', children: [
        '<p:nvGrpSpPr><p:cNvPr id="1" name=""/>'
            '<p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>',
        '<p:grpSpPr/>',
      ]),
    ]),
    '<p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr>',
  ]);
}
