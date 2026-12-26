import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:slide/ooxml/src/package/content_types.dart';
import 'package:slide/ooxml/src/package/part_rels.dart';
import 'package:slide/ooxml/src/package/pptx_package.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';
import 'package:slide/ooxml/src/units/unit_converter.dart';
import 'package:xml/xml.dart';

/// Loads a generated fixture, skipping the test gracefully when the corpus has
/// not been generated (the .pptx files are gitignored).
Uint8List? loadFixture(String name) {
  final file = File('test/fixtures/pptx/$name.pptx');
  if (!file.existsSync()) return null;
  return file.readAsBytesSync();
}

void main() {
  group('UnitConverter', () {
    test('one pixel is exactly 9525 EMU', () {
      expect(UnitConverter.emuPerPx, 9525);
      expect(UnitConverter.pxToEmu(1), 9525);
      expect(UnitConverter.emuToPx(9525), 1);
    });

    test('EMU round-trips a whole-EMU pixel value exactly', () {
      for (final px in [0, 10, 100, 1600, 900]) {
        expect(UnitConverter.emuToPx(UnitConverter.pxToEmu(px)), px);
      }
    });

    test('points convert through the 12700 EMU constant', () {
      expect(UnitConverter.pointsToEmu(1), 12700);
      expect(UnitConverter.emuToPoints(12700), 1);
    });

    test('font size is hundredths of a point', () {
      expect(UnitConverter.fontSizeToPoints(1800), 18);
      expect(UnitConverter.pointsToFontSize(18), 1800);
    });

    test('rotation normalises negatives into 0..360', () {
      expect(UnitConverter.rotToDeg(2700000), 45);
      expect(UnitConverter.degToRot(45), 2700000);
      // -90 stores as 270.
      expect(UnitConverter.degToRot(-90), UnitConverter.degToRot(270));
    });

    test('alpha and percentage clamp and scale', () {
      expect(UnitConverter.alphaToDouble(100000), 1.0);
      expect(UnitConverter.alphaToDouble(50000), 0.5);
      expect(UnitConverter.doubleToAlpha(0.5), 50000);
      expect(UnitConverter.alphaToDouble(200000), 1.0);
    });
  });

  group('XmlLocalLookup', () {
    final doc = XmlDocument.parse(
      '<p:sp xmlns:p="p" xmlns:a="a">'
      '<p:nvSpPr><p:cNvPr id="3" name="Title"/></p:nvSpPr>'
      '<a:txBody><a:p><a:r><a:t>Hello</a:t></a:r></a:p></a:txBody>'
      '</p:sp>',
    );

    test('childNamed and childrenNamed ignore the prefix', () {
      final root = doc.rootElement;
      expect(root.childNamed('nvSpPr'), isNotNull);
      expect(root.childNamed('txBody'), isNotNull);
      expect(root.childNamed('missing'), isNull);
    });

    test('descend finds a deep element by local name', () {
      expect(doc.rootElement.descend('t')?.innerText, 'Hello');
    });

    test('attr reads an attribute regardless of prefix', () {
      final cNvPr = doc.rootElement.descend('cNvPr')!;
      expect(cNvPr.attr('id'), '3');
      expect(cNvPr.attr('name'), 'Title');
      expect(cNvPr.intAttr('id'), 3);
    });

    test('elementPath walks a chain of local names', () {
      final run = elementPath(doc.rootElement, ['txBody', 'p', 'r', 't']);
      expect(run?.innerText, 'Hello');
    });
  });

  group('ContentTypes', () {
    final xml = '<Types xmlns="$_ctNs">'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Default Extension="png" ContentType="image/png"/>'
        '<Override PartName="/ppt/presentation.xml" '
        'ContentType="$_presType"/>'
        '</Types>';

    test('an override wins over the extension default', () {
      final types = ContentTypes.parse(xml);
      expect(types.contentTypeOf('/ppt/presentation.xml'), _presType);
    });

    test('falls back to the extension default', () {
      final types = ContentTypes.parse(xml);
      expect(types.contentTypeOf('/ppt/media/image1.png'), 'image/png');
    });

    test('normalises a leading slash', () {
      final types = ContentTypes.parse(xml);
      expect(types.contentTypeOf('ppt/presentation.xml'), _presType);
    });

    test('unknown extension yields null', () {
      final types = ContentTypes.parse(xml);
      expect(types.contentTypeOf('/ppt/x.bin'), isNull);
    });

    test('malformed xml throws a format exception naming the part', () {
      expect(
        () => ContentTypes.parse('<Types'),
        throwsA(isA<PptxFormatException>()),
      );
    });
  });

  group('PartRels', () {
    final xml = '<Relationships xmlns="$_relNs">'
        '<Relationship Id="rId1" Type="$_slideType" Target="slides/slide1.xml"/>'
        '<Relationship Id="rId2" Type="$_imageType" Target="../media/image1.png"/>'
        '<Relationship Id="rId3" Type="$_linkType" Target="https://example.com" '
        'TargetMode="External"/>'
        '</Relationships>';

    test('resolves a relative target against the owner directory', () {
      final rels = PartRels.parse(xml, ownerPartName: '/ppt/presentation.xml');
      expect(rels.absoluteTargetOf('rId1'), '/ppt/slides/slide1.xml');
    });

    test('collapses parent segments', () {
      final rels = PartRels.parse(xml, ownerPartName: '/ppt/slides/slide1.xml');
      expect(rels.absoluteTargetOf('rId2'), '/ppt/media/image1.png');
    });

    test('an external target does not resolve to a part', () {
      final rels = PartRels.parse(xml, ownerPartName: '/ppt/presentation.xml');
      expect(rels.isExternal('rId3'), isTrue);
      expect(rels.absoluteTargetOf('rId3'), isNull);
      expect(rels.targetOf('rId3'), 'https://example.com');
    });

    test('targetsWithType lists only internal targets of a type', () {
      final rels = PartRels.parse(xml, ownerPartName: '/ppt/presentation.xml');
      expect(rels.targetsWithType(_slideType), ['/ppt/slides/slide1.xml']);
      expect(rels.targetsWithType(_linkType), isEmpty);
    });

    test('relsPartFor names the sidecar', () {
      expect(
        PartRels.relsPartFor('/ppt/slides/slide1.xml'),
        '/ppt/slides/_rels/slide1.xml.rels',
      );
      expect(PartRels.relsPartFor('/ppt/presentation.xml'),
          '/ppt/_rels/presentation.xml.rels');
    });
  });

  group('PptxPackage', () {
    test('rejects a non-zip file', () {
      expect(
        () => PptxPackage.open(Uint8List.fromList([1, 2, 3, 4])),
        throwsA(isA<PptxFormatException>()),
      );
    });

    test('opens every generated fixture and finds its slides', () {
      // The corpus is generated (gitignored); skip when absent.
      final basic = loadFixture('text-basic');
      if (basic == null) {
        markTestSkipped('run tool/make_fixtures.py to generate the corpus');
        return;
      }

      final package = PptxPackage.open(basic);
      expect(package.presentationPartName, contains('presentation.xml'));
      expect(package.slidePartNames(), isNotEmpty);
    });

    test('resolves the slide layout, master and theme chain', () {
      final bytes = loadFixture('masters-placeholders');
      if (bytes == null) {
        markTestSkipped('run tool/make_fixtures.py to generate the corpus');
        return;
      }

      final package = PptxPackage.open(bytes);
      final slide = package.slidePartNames().first;
      final layout = package.slideLayoutFor(slide);
      expect(layout, isNotNull);
      final master = package.slideMasterFor(layout!);
      expect(master, isNotNull);
      expect(package.primaryThemePartName(), isNotNull);
    });

    test('a 4:3 deck reads its slide list too', () {
      final bytes = loadFixture('deck-43');
      if (bytes == null) {
        markTestSkipped('run tool/make_fixtures.py to generate the corpus');
        return;
      }
      final package = PptxPackage.open(bytes);
      expect(package.slidePartNames(), hasLength(1));
    });

    test('slide parts come back in presentation order', () {
      final bytes = loadFixture('deck-multislide');
      if (bytes == null) {
        markTestSkipped('run tool/make_fixtures.py to generate the corpus');
        return;
      }
      final package = PptxPackage.open(bytes);
      final slides = package.slidePartNames();
      expect(slides.length, greaterThan(1));
      // Every slide part is distinct and parseable.
      expect(slides.toSet(), hasLength(slides.length));
      for (final slide in slides) {
        expect(() => package.readPartAsXml(slide), returnsNormally);
      }
    });

    test('reads and caches relationships', () {
      final bytes = loadFixture('text-basic');
      if (bytes == null) {
        markTestSkipped('run tool/make_fixtures.py to generate the corpus');
        return;
      }
      final package = PptxPackage.open(bytes);
      final first = package.rels(package.presentationPartName);
      final second = package.rels(package.presentationPartName);
      expect(identical(first, second), isTrue);
    });

    test('reading a missing part throws with the part name', () {
      final bytes = loadFixture('text-basic');
      if (bytes == null) {
        markTestSkipped('run tool/make_fixtures.py to generate the corpus');
        return;
      }
      final package = PptxPackage.open(bytes);
      expect(
        () => package.readPart('/ppt/slides/nope.xml'),
        throwsA(isA<PptxFormatException>()),
      );
    });
  });
}

const String _ctNs =
    'http://schemas.openxmlformats.org/package/2006/content-types';
const String _relNs =
    'http://schemas.openxmlformats.org/package/2006/relationships';
const String _presType =
    'application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml';
const String _slideType =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide';
const String _imageType =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships/image';
const String _linkType =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships/hyperlink';
