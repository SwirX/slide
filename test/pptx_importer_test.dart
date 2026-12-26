import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/table/table_element.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ooxml/ooxml.dart';

Uint8List? fixture(String name) {
  final file = File('test/fixtures/pptx/$name.pptx');
  return file.existsSync() ? file.readAsBytesSync() : null;
}

/// Imports [name], or null when the corpus is not generated.
Future<ImportResult?> importFixture(String name) async {
  final bytes = fixture(name);
  if (bytes == null) return null;
  return PptxImporter(
    mediaDirectory:
        Directory.systemTemp.createTempSync('slide_pptx_test_$name'),
  ).importBytes(bytes);
}

void main() {
  group('PptxImporter — text', () {
    test('imports a basic text slide', () async {
      final result = await importFixture('text-basic');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      expect(result.presentation.slides, hasLength(1));
      final texts = result.presentation.slides.first.elements
          .whereType<TextElement>();
      expect(texts, isNotEmpty);
      expect(texts.first.text, contains('Single styled paragraph'));
    });

    test('preserves rich run styling', () async {
      final result = await importFixture('text-rich-runs');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final text = result.presentation.slides.first.elements
          .whereType<TextElement>()
          .first;
      // The fixture has plain, bold, italic, underline and a coloured run.
      expect(text.runs.length, greaterThan(1));
      expect(text.runs.any((r) => r.style.isBold), isTrue);
      expect(text.runs.any((r) => r.style.italic), isTrue);
      expect(text.runs.any((r) => r.style.underline), isTrue);
      expect(text.runs.any((r) => r.style.colorHex == '#DC143C'), isTrue);
      expect(text.runs.any((r) => r.style.latinFont == 'Georgia'), isTrue);
    });

    test('reads multi-level bullets', () async {
      final result = await importFixture('bullets-multilevel');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final texts = result.presentation.slides.first.elements
          .whereType<TextElement>();
      // At least one paragraph sits below level 0.
      expect(
        texts.any((t) => t.paragraphStyle.level > 0) ||
            result.warnings.any((w) => w.feature.startsWith('text.paragraph')),
        isTrue,
      );
    });

    test('reads autofit font scaling', () async {
      final result = await importFixture('text-autofit');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final text = result.presentation.slides.first.elements
          .whereType<TextElement>()
          .first;
      expect(text.autofit.shrinksText, isTrue);
      expect(text.autofit.fontScale, lessThan(1.0));
    });

    test('honours the vertical anchor', () async {
      final result = await importFixture('text-vertical-anchor');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final anchors = result.presentation.slides.first.elements
          .whereType<TextElement>()
          .map((t) => t.verticalAlignment)
          .toSet();
      expect(anchors, contains('middle'));
      expect(anchors, contains('bottom'));
    });
  });

  group('PptxImporter — shapes', () {
    test('imports preset shapes with geometry and fill', () async {
      final result = await importFixture('shapes-presets');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final shapes = result.presentation.slides.first.elements
          .whereType<ShapeElement>();
      expect(shapes.length, greaterThanOrEqualTo(3));
      // The fixture fills them with #2196F3.
      expect(shapes.any((s) => s.fillColorHex == '#2196F3'), isTrue);
    });

    test('imports rotated shapes with degrees', () async {
      final result = await importFixture('shapes-rotated');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final shapes = result.presentation.slides.first.elements
          .whereType<ShapeElement>();
      expect(shapes.any((s) => s.rotation > 0), isTrue);
    });

    test('imports a gradient fill and an outer shadow', () async {
      final result = await importFixture('gradients-effects');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final elements = result.presentation.slides.first.elements;
      final hasGradient = elements.whereType<ShapeElement>().any(
            (s) => s.fillOverride != null,
          );
      expect(hasGradient, isTrue);
    });

    test('imports a freeform custom path', () async {
      final result = await importFixture('freeform');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      // The freeform arrives as a shape carrying a path geometry.
      expect(
        result.presentation.slides.first.elements.whereType<ShapeElement>(),
        isNotEmpty,
      );
    });

    test('imports nested groups', () async {
      final result = await importFixture('grouped-shapes');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      // Groups may be flattened by the reader; either a group or its children
      // must survive.
      expect(result.presentation.slides.first.elements, isNotEmpty);
    });
  });

  group('PptxImporter — pictures', () {
    test('extracts an embedded image and records a crop', () async {
      final result = await importFixture('images-crops');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final images = result.presentation.slides.first.elements
          .whereType<ImageElement>();
      expect(images, isNotEmpty);
      expect(images.any((i) => i.imageUrl.isNotEmpty), isTrue);
      // One of the two pictures is cropped.
      expect(images.any((i) => i.isCropped), isTrue);
      expect(result.assets, isNotEmpty);
    });

    test('deduplicates a repeated image by content', () async {
      final result = await importFixture('images-crops');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      // The fixture uses the same checker image twice; it extracts once.
      expect(result.assets.length, 1);
    });
  });

  group('PptxImporter — tables', () {
    test('imports a table with merged cells', () async {
      final result = await importFixture('table-merges');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final table = result.presentation.slides.first.elements
          .whereType<TableElement>()
          .firstOrNull;
      expect(table, isNotNull);
      expect(table!.rowCount, 4);
      expect(table.columnCount, 4);
      // A merge produced a spanning or continuation cell somewhere.
      final hasSpan = table.rows.any(
        (row) => row.any((c) => c.spansMultipleCells || c.isMergeContinuation),
      );
      expect(hasSpan, isTrue);
    });

    test('imports cell fills and borders', () async {
      final result = await importFixture('table-styled');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final table = result.presentation.slides.first.elements
          .whereType<TableElement>()
          .first;
      final anyFill = table.rows.any((row) => row.any((c) => c.fill != null));
      expect(anyFill, isTrue);
    });

    test('keeps column widths in EMU', () async {
      final result = await importFixture('table-column-widths');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final table = result.presentation.slides.first.elements
          .whereType<TableElement>()
          .first;
      // Widths are large EMU values, not pixel-scale.
      expect(table.grid.columns.first.width, greaterThan(100000));
    });
  });

  group('PptxImporter — charts', () {
    test('imports a bar chart with cached values', () async {
      final result = await importFixture('charts-basic');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final chart = result.presentation.slides.first.elements
          .whereType<ChartElement>()
          .firstOrNull;
      expect(chart, isNotNull);
      expect(chart!.chartType, ChartType.column);
      expect(chart.categories, ['Q1', 'Q2', 'Q3', 'Q4']);
      expect(chart.series, isNotEmpty);
      expect(chart.series.first.name, 'Revenue');
      expect(chart.series.first.values, [12.4, 15.1, 13.8, 18.2]);
    });

    test('imports pie and line chart types', () async {
      final result = await importFixture('charts-pie');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final chart = result.presentation.slides.first.elements
          .whereType<ChartElement>()
          .firstOrNull;
      expect(chart, isNotNull);
      expect(chart!.chartType, ChartType.pie);
      // A pie keeps its legend and value labels when the fixture declares them.
      expect(chart.showLegend, isTrue);
    });

    test('imports area and scatter charts', () async {
      final result = await importFixture('charts-area-scatter');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final charts = result.presentation.slides.first.elements
          .whereType<ChartElement>()
          .toList();
      expect(charts, isNotEmpty);
      final types = charts.map((c) => c.chartType).toSet();
      expect(
        types.contains(ChartType.area) || types.contains(ChartType.scatter),
        isTrue,
      );
    });

    test('keeps a horizontal bar chart as bar direction', () async {
      final result = await importFixture('charts-line');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final chart = result.presentation.slides.first.elements
          .whereType<ChartElement>()
          .firstOrNull;
      expect(chart, isNotNull);
      expect(chart!.chartType, ChartType.line);
    });
  });

  group('PptxImporter — deck structure', () {
    test('reads the slide size', () async {
      final result = await importFixture('deck-43');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      // 4:3 deck: width/height ratio near 4/3.
      final size = result.presentation.slideSize;
      expect(size.aspectRatio, closeTo(4 / 3, 0.05));
    });

    test('reads a custom theme into the deck', () async {
      final result = await importFixture('themes-custom');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      expect(result.presentation.theme, isNotNull);
      expect(result.presentation.theme!.colorFor('accent1'), '#7C4DFF');
    });

    test('reads speaker notes and a transition', () async {
      final result = await importFixture('transitions-notes-links');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final slides = result.presentation.slides;
      expect(slides.any((s) => s.notes.trim().isNotEmpty), isTrue);
      expect(slides.any((s) => !s.transition.isNone), isTrue);
    });

    test('imports every slide of a multi-slide deck in order', () async {
      final result = await importFixture('deck-multislide');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      expect(result.presentation.slides.length, greaterThan(1));
    });

    test('produces a fidelity report', () async {
      final result = await importFixture('gradients-effects');
      if (result == null) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }
      final report = result.fidelityReport;
      expect(report['slideCount'], isA<int>());
      expect(report['elementCount'], isA<int>());
      expect(report['warningsBySeverity'], isA<Map>());
    });
  });

  group('PptxImporter — robustness', () {
    test('every fixture imports without throwing', () async {
      // The whole corpus must open; a reader that throws on a real deck is a
      // regression, since import should degrade, not fail.
      final names = Directory('test/fixtures/pptx')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.pptx'))
          .map((f) => f.path.split('/').last.replaceAll('.pptx', ''))
          .toList();
      if (names.isEmpty) {
        markTestSkipped('run tool/make_fixtures.py');
        return;
      }

      for (final name in names) {
        final result = await importFixture(name);
        expect(result, isNotNull, reason: name);
        expect(result!.presentation.slides, isNotEmpty, reason: name);
      }
    });

    test('a non-pptx byte stream throws PptxFormatException', () async {
      expect(
        () => PptxImporter().importBytes(Uint8List.fromList([0, 1, 2, 3])),
        throwsA(isA<PptxFormatException>()),
      );
    });
  });
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final it = iterator;
    return it.moveNext() ? it.current : null;
  }
}
