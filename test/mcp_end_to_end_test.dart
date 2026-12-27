import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/table/table_element.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ooxml/ooxml.dart';

import 'support/mcp_harness.dart';

/// End-to-end proof of the AI path: an agent authors a deck over MCP, exports
/// it as .pptx, and the app's own importer reads that file back.
///
/// This is the contract that matters most — an agent's deck has to open in
/// PowerPoint *and* survive a trip back through Slide, otherwise MCP output is
/// a one-way door.
void main() {
  test('a deck authored over MCP exports and re-imports intact', () async {
    final agent = McpAgentHarness();
    final dir = Directory.systemTemp.createTempSync('mcp_e2e_');
    final pptxPath = '${dir.path}/board-update.pptx';

    await agent.call('create_presentation', {'title': 'Q2 Board Update'});
    await agent.call('set_theme', {
      'colors': {'accent1': '#0D99FF', 'dk1': '#111318'},
      'majorFont': 'Inter',
    });

    await agent.call('build_slide', {
      'title': 'Cover',
      'backgroundColorHex': '#0B0D12',
      'notes': 'Welcome the board.',
      'elements': [
        {
          'type': 'text',
          'text': 'Q2 Board Update',
          'x': 80,
          'y': 330,
          'width': 1440,
          'height': 120,
          'fontSize': 72,
          'bold': true,
          'colorHex': '#FFFFFF',
          'align': 'center',
        },
      ],
    });

    await agent.call('build_slide', {
      'title': 'Revenue',
      'transition': 'fade',
      'elements': [
        {
          'type': 'chart',
          'chartType': 'column',
          'x': 80,
          'y': 160,
          'width': 900,
          'height': 560,
          'categories': ['Q1', 'Q2', 'Q3', 'Q4'],
          'series': [
            {'name': 'Revenue', 'values': [4.2, 5.1, 5.8, 6.4]},
            {'name': 'Forecast', 'values': [4.4, 5.2, 6.0, 6.6]},
          ],
        },
      ],
    });

    await agent.call('build_slide', {
      'title': 'Segments',
      'elements': [
        {
          'type': 'table',
          'x': 80,
          'y': 170,
          'width': 1000,
          'height': 300,
          'firstRowIsHeader': true,
          'rows': [
            ['Segment', 'Q2', 'QoQ'],
            ['Enterprise', '2.4', '+18%'],
            ['SMB', '1.1', '+4%'],
          ],
        },
      ],
    });

    await agent.call('build_slide', {
      'title': 'Plan',
      'transition': 'push',
      'elements': [
        {
          'type': 'shape',
          'geometry': 'roundRect',
          'x': 80,
          'y': 160,
          'width': 440,
          'height': 420,
          'fillColorHex': '#0D99FF',
        },
        {
          'type': 'text',
          'text': 'Ship the enterprise tier',
          'x': 100,
          'y': 290,
          'width': 400,
          'fontSize': 24,
          'colorHex': '#FFFFFF',
        },
      ],
    });

    final export = await agent.call('export_pptx', {'path': pptxPath});
    expect(export['droppedElements'], 0,
        reason: 'nothing the agent built may be dropped on export');
    expect(File(pptxPath).existsSync(), isTrue);

    // Now read the agent's file back with the app's own importer.
    final bytes = File(pptxPath).readAsBytesSync();
    final imported = await PptxImporter(
      mediaDirectory: Directory.systemTemp.createTempSync('mcp_e2e_media_'),
    ).importBytes(bytes);
    final Presentation deck = imported.presentation;

    expect(deck.title, 'Q2 Board Update');
    expect(deck.slides, hasLength(4));

    final cover = deck.slides[0];
    expect(cover.backgroundColorHex.toUpperCase(), contains('0B0D12'));
    expect(cover.notes, contains('Welcome the board'));
    expect(
      cover.elements.whereType<TextElement>().map((t) => t.text).join(),
      contains('Q2 Board Update'),
    );

    final charts = deck.slides[1].elements.whereType<ChartElement>().toList();
    expect(charts, hasLength(1));
    expect(charts.first.chartType, ChartType.column);
    expect(charts.first.categories, ['Q1', 'Q2', 'Q3', 'Q4']);
    expect(charts.first.series, hasLength(2));
    expect(charts.first.series.first.values, [4.2, 5.1, 5.8, 6.4]);
    expect(charts.first.series.first.name, 'Revenue');
    expect(deck.slides[1].effectiveTransition.type.name, 'fade');

    final tables = deck.slides[2].elements.whereType<TableElement>().toList();
    expect(tables, hasLength(1));
    expect(tables.first.rows, hasLength(3));
    expect(tables.first.rows.first.first.text, 'Segment');

    expect(deck.slides[3].effectiveTransition.type.name, 'push');
    expect(
      deck.slides[3].elements.where((e) => e.type.name == 'shape'),
      hasLength(1),
    );
    expect(
      deck.slides[3].elements
          .whereType<TextElement>()
          .map((t) => t.text)
          .join(),
      contains('Ship the enterprise tier'),
    );
  });
}