import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/chart/chart_series.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/document/models/text/text_run.dart';
import 'package:slide/ooxml/ooxml.dart';

/// Exports [presentation] and immediately re-imports it.
Future<ImportResult> roundTrip(Presentation presentation) async {
  final exported = PptxExporter().exportBytes(presentation);
  return PptxImporter(
    mediaDirectory:
        Directory.systemTemp.createTempSync('pptx_roundtrip_test'),
  ).importBytes(exported.bytes);
}

void main() {
  group('PptxExporter — round trip', () {
    late Presentation original;

    setUpAll(() {
      original = Presentation(
        id: 'p1',
        title: 'Round Trip',
        author: 'Test Suite',
        slides: [
          Slide(
            id: 's1',
            title: 'First',
            elements: [
              TextElement(
                id: 'txt1',
                runs: [TextRun(text: 'Hello')],
                boundingBox: const [100, 100, 400, 60],
              ),
              ShapeElement(
                id: 'shp1',
                shapeType: 'rect',
                boundingBox: const [50, 200, 300, 200],
                fillColorHex: '#FF0000',
              ),
            ],
            notes: 'Speaker notes for slide 1',
          ),
          Slide(
            id: 's2',
            title: 'Second',
            elements: [
              TextElement(
                id: 'txt2',
                runs: [TextRun(text: 'Second slide')],
                boundingBox: const [50, 50, 500, 80],
              ),
            ],
          ),
        ],
      );
    });

    test('preserves slide count', () async {
      final imported = await roundTrip(original);
      expect(imported.presentation.slides, hasLength(2));
    });

    test('preserves text content', () async {
      final imported = await roundTrip(original);
      final texts = imported.presentation.slides[0].elements
          .whereType<TextElement>();
      expect(texts, isNotEmpty);
      expect(texts.first.text, contains('Hello'));
    });

    test('preserves shape fill colour', () async {
      final imported = await roundTrip(original);
      final shapes = imported.presentation.slides[0].elements
          .whereType<ShapeElement>();
      expect(shapes, isNotEmpty);
      expect(shapes.first.fillColorHex.toUpperCase(), contains('FF0000'));
    });

    test('preserves speaker notes', () async {
      final imported = await roundTrip(original);
      expect(
        imported.presentation.slides[0].notes,
        contains('Speaker notes'),
      );
      expect(imported.presentation.slides[1].notes, isEmpty);
    });

    test('preserves author name', () async {
      final imported = await roundTrip(original);
      expect(imported.presentation.author, 'Test Suite');
    });

    test('exports valid zip bytes', () {
      final result = PptxExporter().exportBytes(Presentation(
        id: 'p0',
        title: 'Empty',
        slides: const [],
      ));
      expect(result.bytes.length, greaterThan(200));
      // A basic zip validation: PK magic bytes.
      expect(result.bytes[0], 0x50);
      expect(result.bytes[1], 0x4B);
    });
  });

  group('PptxExporter — charts', () {
    test('chart cached values round-trip', () async {
      final chart = ChartElement(
        id: 'c1',
        chartType: ChartType.column,
        categories: const ['Q1', 'Q2'],
        series: const [
          ChartSeries(name: 'Revenue', values: [12.4, 15.1]),
        ],
        boundingBox: const [100, 100, 500, 300],
      );
      final presentation = Presentation(
        id: 'pc',
        title: 'Chart deck',
        slides: [
          Slide(
            id: 'cs1',
            title: 'Chart',
            elements: [chart],
          ),
        ],
      );

      final imported = await roundTrip(presentation);
      final charts = imported.presentation.slides.first.elements
          .whereType<ChartElement>()
          .toList();
      expect(charts, hasLength(1));
      expect(charts.first.chartType, ChartType.column);
      expect(charts.first.categories, ['Q1', 'Q2']);
      expect(charts.first.series.single.name, 'Revenue');
      expect(charts.first.series.single.values, [12.4, 15.1]);
    });
  });
}
