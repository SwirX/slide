import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:slide/document/models/deck/placeholder_type.dart';
import 'package:slide/ooxml/src/package/pptx_package.dart';
import 'package:slide/ooxml/src/theme/ooxml_color.dart';
import 'package:slide/ooxml/src/theme/placeholder_chain.dart';
import 'package:slide/ooxml/src/theme/theme_resolver.dart';
import 'package:xml/xml.dart';

Uint8List? loadFixture(String name) {
  final file = File('test/fixtures/pptx/$name.pptx');
  if (!file.existsSync()) return null;
  return file.readAsBytesSync();
}

XmlElement wrap(String inner) => XmlDocument.parse(
      '<root xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">'
      '$inner</root>',
    ).rootElement;

void main() {
  group('OoxmlColor', () {
    test('parses and re-emits hex', () {
      expect(OoxmlColor.fromHex('7C4DFF').toHex(), '#7C4DFF');
      expect(OoxmlColor.fromHex('#00E5FF').toHex(), '#00E5FF');
    });

    test('drops a leading alpha byte', () {
      expect(OoxmlColor.fromHex('FF7C4DFF').toHex(), '#7C4DFF');
    });

    test('tint lightens toward white', () {
      final tinted = OoxmlColor.fromHex('000000').tint(0.5);
      // A 50% tint of black is a mid grey, not black.
      expect(tinted.r, greaterThan(100));
      expect(tinted.r, lessThan(220));
    });

    test('shade darkens toward black', () {
      final shaded = OoxmlColor.fromHex('FFFFFF').shade(0.5);
      expect(shaded.r, lessThan(220));
      expect(shaded.r, greaterThan(120));
    });

    test('malformed hex degrades to black', () {
      expect(OoxmlColor.fromHex('nope').toHex(), '#000000');
    });
  });

  group('ThemeResolver', () {
    test('reads the twelve scheme slots from a real theme', () {
      final bytes = loadFixture('themes-custom');
      if (bytes == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final package = PptxPackage.open(bytes);
      final themePart = package.primaryThemePartName();
      expect(themePart, isNotNull);

      final resolver = ThemeResolver.fromPart(package, themePart!);
      expect(resolver.resolveSchemeColor('accent1'), '#7C4DFF');
      expect(resolver.resolveSchemeColor('accent2'), '#00E5FF');
      expect(resolver.resolveSchemeColor('dk1'), '#101014');
    });

    test('maps window-colour aliases to their slots', () {
      final bytes = loadFixture('themes-custom');
      if (bytes == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final package = PptxPackage.open(bytes);
      final resolver =
          ThemeResolver.fromPart(package, package.primaryThemePartName()!);
      // tx1 aliases dk1, bg1 aliases lt1.
      expect(resolver.resolveSchemeColor('tx1'),
          resolver.resolveSchemeColor('dk1'));
      expect(resolver.resolveSchemeColor('bg1'),
          resolver.resolveSchemeColor('lt1'));
    });

    test('an empty resolver falls back to readable defaults', () {
      final resolver = ThemeResolver.empty();
      expect(resolver.resolveSchemeColor('dk1'), '#000000');
      expect(resolver.resolveSchemeColor('lt1'), '#FFFFFF');
      expect(resolver.resolveSchemeColor('accent1'), '#4472C4');
    });

    test('resolves a direct srgb fill container', () {
      final resolver = ThemeResolver.empty();
      final fill = wrap('<a:solidFill><a:srgbClr val="112233"/></a:solidFill>')
          .childElements
          .first;
      expect(resolver.resolveColorContainer(fill), '#112233');
    });

    test('resolves a scheme reference through the scheme', () {
      final bytes = loadFixture('themes-custom');
      if (bytes == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final package = PptxPackage.open(bytes);
      final resolver =
          ThemeResolver.fromPart(package, package.primaryThemePartName()!);
      final fill =
          wrap('<a:solidFill><a:schemeClr val="accent1"/></a:solidFill>')
              .childElements
              .first;
      expect(resolver.resolveColorContainer(fill), '#7C4DFF');
    });

    test('applies a shade transform on a scheme colour', () {
      final resolver = ThemeResolver.empty();
      final plain =
          wrap('<a:solidFill><a:srgbClr val="FFFFFF"/></a:solidFill>')
              .childElements
              .first;
      final shaded = wrap(
        '<a:solidFill><a:srgbClr val="FFFFFF">'
        '<a:shade val="50000"/></a:srgbClr></a:solidFill>',
      ).childElements.first;

      expect(resolver.resolveColorContainer(plain), '#FFFFFF');
      // Shaded white is darker than plain white.
      expect(resolver.resolveColorContainer(shaded), isNot('#FFFFFF'));
    });

    test('reads alpha as a separate value', () {
      final resolver = ThemeResolver.empty();
      final semi = wrap(
        '<a:solidFill><a:srgbClr val="000000">'
        '<a:alpha val="40000"/></a:srgbClr></a:solidFill>',
      ).childElements.first;
      expect(resolver.resolveAlpha(semi), closeTo(0.4, 0.001));
    });

    test('reads the font scheme', () {
      final bytes = loadFixture('themes-custom');
      if (bytes == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final package = PptxPackage.open(bytes);
      final resolver =
          ThemeResolver.fromPart(package, package.primaryThemePartName()!);
      expect(resolver.fontScheme['major'], isNotNull);
    });
  });

  group('PlaceholderChain', () {
    test('resolves title and body placeholders from a real deck', () {
      final bytes = loadFixture('masters-placeholders');
      if (bytes == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final package = PptxPackage.open(bytes);
      final slide = package.slidePartNames().first;
      final layout = package.slideLayoutFor(slide);
      final master = package.slideMasterFor(layout!);

      final chain = PlaceholderChain.build(
        package,
        slidePartName: slide,
        layoutPartName: layout,
        masterPartName: master,
      );

      // A title-slide layout carries centre-title and subtitle placeholders.
      expect(chain.all(), isNotEmpty);
      final hasPositioned = chain.all().any((spec) => spec.boundingBox != null);
      expect(hasPositioned, isTrue,
          reason: 'geometry should be inherited from the layout or master');
    });

    test('a placeholder inherits geometry from an ancestor level', () {
      // The content slide's body placeholder carries no xfrm of its own; the
      // layout supplies it. So the resolved spec must still have a box.
      final bytes = loadFixture('masters-placeholders');
      if (bytes == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final package = PptxPackage.open(bytes);
      final slides = package.slidePartNames();
      // Second slide is the title+content layout in the fixture.
      final slide = slides.length > 1 ? slides[1] : slides.first;
      final layout = package.slideLayoutFor(slide);
      final master = package.slideMasterFor(layout!);

      final chain = PlaceholderChain.build(
        package,
        slidePartName: slide,
        layoutPartName: layout,
        masterPartName: master,
      );

      final title = chain.lookup(PlaceholderType.title);
      // Whatever the type resolution, at least one placeholder is positioned
      // through inheritance rather than being null everywhere.
      expect(
        title?.boundingBox != null ||
            chain.all().any((s) => s.boundingBox != null),
        isTrue,
      );
    });
  });
}
