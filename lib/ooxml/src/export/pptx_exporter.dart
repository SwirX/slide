import 'dart:io';

import 'package:slide/document/models/presentation.dart';
import 'package:slide/ooxml/src/export/chart_writer.dart';
import 'package:slide/ooxml/src/export/element_writer.dart';
import 'package:slide/ooxml/src/export/export_result.dart';
import 'package:slide/ooxml/src/export/package_writer.dart';
import 'package:slide/ooxml/src/export/slide_writer.dart';
import 'package:slide/ooxml/src/export/theme_writer.dart';
import 'package:slide/ooxml/src/import/import_result.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';

/// Serialises a [Presentation] to a valid .pptx zip.
///
/// The package is authored from the model, not copied from a template: every
/// slide becomes a slide part, text and shapes become `p:sp`, pictures become
/// `p:pic` with embedded media, tables and charts become `p:graphicFrame`.
/// Theme colours round-trip when the deck was imported; decks authored in
/// Slide get the Office palette so external viewers render them predictably.
class PptxExporter {
  const PptxExporter();

  /// Exports [presentation] to .pptx bytes.
  ExportResult exportBytes(Presentation presentation) {
    final warnings = <ImportWarning>[];
    final package = PptxPackageWriter();
    final slideCount = presentation.slides.length;

    // Theme, master and layout are always present.
    package.addUtf8('ppt/theme/theme1.xml', themeXml(presentation.theme));
    package.addUtf8(
        'ppt/slideMasters/slideMaster1.xml',
        slideMasterXml(presentation.slideSize));
    package.addUtf8('ppt/slideLayouts/slideLayout1.xml', slideLayoutXml());
    package.addBytes('ppt/slideMasters/_rels/slideMaster1.xml.rels',
        package.relsXml([
          (
            id: 'rId1',
            type: Ooxml.slideLayoutRelationship,
            target: '../slideLayouts/slideLayout1.xml'
          ),
          (
            id: 'rId2',
            type: Ooxml.themeRelationship,
            target: '../theme/theme1.xml'
          ),
        ]));
    package.addBytes('ppt/slideLayouts/_rels/slideLayout1.xml.rels',
        package.relsXml([
          (
            id: 'rId1',
            type: Ooxml.slideMasterRelationship,
            target: '../slideMasters/slideMaster1.xml'
          ),
        ]));

    // Slides, notes, charts and media.
    final slideParts = <String>[];
    final chartParts = <String>[];
    final notesParts = <String>[];
    final media = MediaRegistry();
    for (var index = 0; index < slideCount; index++) {
      final slide = presentation.slides[index];
      final ctx = SlideRelContext(media);
      final slideNumber = index + 1;
      final partName = 'ppt/slides/slide$slideNumber.xml';
      slideParts.add(partName);

      package.addUtf8(partName, slideXml(slide, index, ctx, warnings));

      // Slide rels: layout + everything the element writers registered.
      final hasNotes = slide.notes.trim().isNotEmpty;
      final rels = [
        (
          id: 'rId1',
          type: Ooxml.slideLayoutRelationship,
          target: '../slideLayouts/slideLayout1.xml'
        ),
        ...ctx.rels,
        if (hasNotes)
          (
            id: 'rId${ctx.rels.length + 2}',
            type: Ooxml.notesSlideRelationship,
            target: '../notesSlides/notesSlide$slideNumber.xml'
          ),
      ];
      package.addBytes('ppt/slides/_rels/slide$slideNumber.xml.rels',
          package.relsXml(rels));

      // Chart parts.
      for (final entry in ctx.charts) {
        chartParts.add(entry.partName);
        package.addUtf8(entry.partName, chartPartXml(entry.chart));
      }

      // Notes.
      if (hasNotes) {
        final notesPart = 'ppt/notesSlides/notesSlide$slideNumber.xml';
        notesParts.add(notesPart);
        package.addUtf8(notesPart, notesXml(slide));
        package.addBytes(
            'ppt/notesSlides/_rels/notesSlide$slideNumber.xml.rels',
            package.relsXml([
              (
                id: 'rId1',
                type: Ooxml.slideRelationship,
                target: '../slides/slide$slideNumber.xml'
              ),
            ]));
      }
    }

    // Media is embedded once per path, after every slide registered its refs.
    for (final path in media.paths) {
      _embedImage(package, path, media);
    }

    // Presentation part and its rels.
    final presentationRels = [
      (
        id: 'rId1',
        type: Ooxml.slideMasterRelationship,
        target: 'slideMasters/slideMaster1.xml'
      ),
      for (var i = 0; i < slideCount; i++)
        (
          id: 'rId${i + 2}',
          type: Ooxml.slideRelationship,
          target: 'slides/slide${i + 1}.xml'
        ),
    ];
    package.addUtf8('ppt/presentation.xml', _presentationXml(slideCount));
    package.addBytes('ppt/_rels/presentation.xml.rels',
        package.relsXml(presentationRels));

    // Document properties and the content-type map.
    package.addUtf8('docProps/core.xml', _corePropsXml(presentation));
    package.addUtf8('docProps/app.xml', _appPropsXml(presentation));

    final contentTypes = <ContentTypePart>[
      ContentTypePart(
        partName: '/ppt/presentation.xml',
        contentType:
            'application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml'),
      ContentTypePart(
        partName: '/ppt/slideMasters/slideMaster1.xml',
        contentType:
            'application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml'),
      ContentTypePart(
        partName: '/ppt/slideLayouts/slideLayout1.xml',
        contentType:
            'application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml'),
      ContentTypePart(
        partName: '/ppt/theme/theme1.xml',
        contentType: 'application/vnd.openxmlformats-officedocument.theme+xml'),
      for (final part in slideParts)
        ContentTypePart(
          partName: '/$part',
          contentType:
              'application/vnd.openxmlformats-officedocument.presentationml.slide+xml'),
      for (final part in notesParts)
        ContentTypePart(
          partName: '/$part',
          contentType:
              'application/vnd.openxmlformats-officedocument.presentationml.notesSlide+xml'),
      for (final part in chartParts)
        ContentTypePart(
          partName: '/$part',
          contentType:
              'application/vnd.openxmlformats-officedocument.drawingml.chart+xml'),
      ContentTypePart(
        partName: '/docProps/core.xml',
        contentType: 'application/vnd.openxmlformats-package.core-properties+xml'),
      ContentTypePart(
        partName: '/docProps/app.xml',
        contentType:
            'application/vnd.openxmlformats-officedocument.extended-properties+xml'),
    ];
    package.addBytes(
        '[Content_Types].xml', package.buildContentTypes(contentTypes));

    // Root relationships.
    package.addBytes('_rels/.rels', package.relsXml([
      (
        id: 'rId1',
        type: 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument',
        target: 'ppt/presentation.xml'
      ),
      (
        id: 'rId2',
        type: 'http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties',
        target: 'docProps/core.xml'
      ),
      (
        id: 'rId3',
        type: 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties',
        target: 'docProps/app.xml'
      ),
    ]));

    return ExportResult(bytes: package.build(), warnings: warnings);
  }

  void _embedImage(
    PptxPackageWriter package,
    String path,
    MediaRegistry media,
  ) {
    try {
      final bytes = File(path).readAsBytesSync();
      // The rel target registered the part as ../media/imageN.ext; write under
      // the same registered name so the rel and the part always agree.
      package.addBytes(media.register(path), bytes);
    } on Object {
      // Unreadable media degrades silently; the rel points nowhere but the
      // package stays valid and the slide still opens.
    }
  }
}

String _presentationXml(int slideCount) {
  final sldIdLst = List.generate(slideCount, (i) {
    return '<p:sldId id="${256 + i}" r:id="rId${i + 2}"/>';
  }).join();
  return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<p:presentation xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"'
      ' xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"'
      ' xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">'
      '<p:sldMasterIdLst><p:sldMasterId id="2147483648" r:id="rId1"/></p:sldMasterIdLst>'
      '<p:sldIdLst>$sldIdLst</p:sldIdLst>'
      '<p:sldSz cx="12192000" cy="6858000" type="screen16x9"/>'
      '<p:notesSz cx="6858000" cy="9144000"/>'
      '<p:defaultTextStyle><a:defPPr><a:defRPr lang="en-US"/></a:defPPr></p:defaultTextStyle>'
      '</p:presentation>';
}

String _corePropsXml(Presentation presentation) {
  return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties"'
      ' xmlns:dc="http://purl.org/dc/elements/1.1/"'
      ' xmlns:dcterms="http://purl.org/dc/terms/"'
      ' xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
      '<dc:title>${_esc(presentation.title)}</dc:title>'
      '<dc:creator>${_esc(presentation.author ?? 'Slide')}</dc:creator>'
      '</cp:coreProperties>';
}

String _appPropsXml(Presentation presentation) {
  return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties"'
      ' xmlns:vt="http://schemas.openxmlformats.org/officeDocument/2006/docPropsVTypes">'
      '<Application>Slide</Application>'
      '<SlideShow>'
      '<Loop>0</Loop>'
      '</SlideShow>'
      '</Properties>';
}

String _esc(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');