import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/deck/fallback_strategy.dart';
import 'package:slide/document/models/deck/placeholder_type.dart';
import 'package:slide/document/models/deck/slide_size.dart';
import 'package:slide/document/models/deck/theme_slots.dart';
import 'package:slide/document/models/deck/transition_field.dart';
import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/chart/chart_series.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/geometry/geometry_ref.dart';
import 'package:slide/document/models/geometry/path_op.dart';
import 'package:slide/document/models/paint/effect_model.dart';
import 'package:slide/document/models/paint/fill_model.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/smartart/smart_art_element.dart';
import 'package:slide/document/models/smartart/smart_art_node.dart';
import 'package:slide/document/models/table/table_cell.dart';
import 'package:slide/document/models/table/table_element.dart';
import 'package:slide/document/models/table/table_grid.dart';
import 'package:slide/document/models/text/autofit_config.dart';
import 'package:slide/document/models/text/bullet_config.dart';
import 'package:slide/document/models/text/paragraph_style.dart';
import 'package:slide/document/models/text/run_style.dart';
import 'package:slide/document/models/text/text_run.dart';
import 'package:slide/document/models/text_element.dart';

/// Round-trips [element] through JSON, which is what every persistence path
/// does, so a serialization gap shows up here rather than on open.
T roundTrip<T extends Element>(T element) =>
    Element.fromJson(jsonDecode(jsonEncode(element.toJson())) as Map<String, dynamic>)
        as T;

void main() {
  group('RunStyle', () {
    test('round-trips every field', () {
      const style = RunStyle(
        fontSize: 28,
        fontFamily: 'Georgia',
        fontWeight: 700,
        italic: true,
        underline: true,
        strikethrough: true,
        colorHex: '#DC143C',
        latinFont: 'Georgia Pro',
      );

      final decoded = RunStyle.fromJson(
        jsonDecode(jsonEncode(style.toJson())) as Map<String, dynamic>,
      );

      expect(decoded, style);
      expect(decoded.isBold, isTrue);
    });

    test('defaults fill in for an empty payload', () {
      final decoded = RunStyle.fromJson(const {});

      expect(decoded, const RunStyle());
      expect(decoded.colorHex, isNull);
      expect(decoded.isBold, isFalse);
    });
  });

  group('TextRun', () {
    test('coalesce merges adjacent runs sharing a style', () {
      final merged = TextRun.coalesce(const [
        TextRun(text: 'Hello '),
        TextRun(text: 'world'),
        TextRun(text: '!', style: RunStyle(fontWeight: 700)),
      ]);

      expect(merged, hasLength(2));
      expect(merged.first.text, 'Hello world');
      expect(merged.last.text, '!');
    });

    test('joinText concatenates in order', () {
      expect(
        TextRun.joinText(const [TextRun(text: 'a'), TextRun(text: 'bc')]),
        'abc',
      );
    });

    test('preserves an empty run, which carries trailing formatting', () {
      final decoded = TextRun.fromJson(
        const {'t': '', 's': {'fw': 700}},
      );

      expect(decoded.isEmpty, isTrue);
      expect(decoded.style.fontWeight, 700);
    });
  });

  group('ParagraphStyle', () {
    test('round-trips with a bullet', () {
      const style = ParagraphStyle(
        align: ParagraphStyle.alignCenter,
        bullet: BulletConfig.autoNumber(scheme: 'alphaLcParenR', start: 3),
        level: 4,
        lineSpacing: 1.5,
        spaceBefore: 6,
        spaceAfter: 8,
      );

      final decoded = ParagraphStyle.fromJson(
        jsonDecode(jsonEncode(style.toJson())) as Map<String, dynamic>,
      );

      expect(decoded, style);
      expect(decoded.hasBullet, isTrue);
      expect(decoded.bullet!.numType, 'alphaLcParenR');
    });

    test('clamps a level above the OOXML maximum', () {
      expect(ParagraphStyle.fromJson(const {'lvl': 99}).level, 8);
    });

    test('an unknown alignment degrades to left', () {
      expect(
        ParagraphStyle.fromJson(const {'al': 'sideways'}).align,
        ParagraphStyle.alignLeft,
      );
    });
  });

  group('AutofitConfig', () {
    test('shrink mode scales the font size', () {
      const autofit = AutofitConfig(
        mode: AutofitConfig.modeShrink,
        fontScale: 0.5,
      );

      expect(autofit.scaledFontSize(32), 16);
      expect(autofit.shrinksText, isTrue);
    });

    test('a zero scale is clamped so text cannot vanish', () {
      expect(AutofitConfig.fromJson(const {'fs': 0}).fontScale, 0.05);
    });
  });

  group('FillModel', () {
    test('solid round-trips with alpha', () {
      const fill = SolidFill(colorHex: '#123456', alpha: 0.25);
      final decoded = FillModel.fromJson(
        jsonDecode(jsonEncode(fill.toJson())) as Map<String, dynamic>,
      );
      expect(decoded, fill);
    });

    test('gradient round-trips stops and tile mode', () {
      const fill = GradientFill(
        type: GradientFill.radial,
        angle: 45,
        stops: [
          GradientStop(position: 0, colorHex: '#000000'),
          GradientStop(position: 1, colorHex: '#FFFFFF', alpha: 0.5),
        ],
        tile: TileMode.tileMirror,
      );

      final decoded = FillModel.fromJson(
        jsonDecode(jsonEncode(fill.toJson())) as Map<String, dynamic>,
      ) as GradientFill;

      expect(decoded, fill);
      expect(decoded.stops, hasLength(2));
      expect(decoded.tile, TileMode.tileMirror);
    });

    test('pattern and picture round-trip', () {
      const pattern = PatternFill(
        type: 'ltUpDiag',
        fgHex: '#9C27B0',
        bgHex: '#F3E5F5',
      );
      const picture = PictureFill(assetRef: 'asset-1', mode: PictureFill.modeTile);

      expect(
        FillModel.fromJson(
            jsonDecode(jsonEncode(pattern.toJson())) as Map<String, dynamic>),
        pattern,
      );
      expect(
        FillModel.fromJson(
            jsonDecode(jsonEncode(picture.toJson())) as Map<String, dynamic>),
        picture,
      );
    });

    test('an unknown kind degrades to a transparent solid', () {
      final decoded = FillModel.fromJson(const {'k': 'hologram'});

      expect(decoded, isA<SolidFill>());
      expect((decoded as SolidFill).isTransparent, isTrue);
    });
  });

  group('EffectModel', () {
    test('outer shadow round-trips', () {
      const effect = OuterShadow(
        blur: 8,
        distance: 4,
        direction: 135,
        colorHex: '#222222',
        alpha: 0.6,
      );

      final decoded = EffectModel.fromJson(
        jsonDecode(jsonEncode(effect.toJson())) as Map<String, dynamic>,
      );

      expect(decoded, effect);
      expect(decoded.isNoop, isFalse);
    });

    test('a zero-alpha shadow reports itself as a noop', () {
      expect(const OuterShadow(alpha: 0).isNoop, isTrue);
    });

    test('an unknown kind degrades to NoEffect', () {
      expect(EffectModel.fromJson(const {'k': 'bevel'}), const NoEffect());
    });
  });

  group('GeometryRef', () {
    test('preset round-trips adjust values', () {
      const geometry = GeometryPreset(
        id: 'roundRect',
        adjustValues: {'adj': 0.25},
      );

      final decoded = GeometryRef.fromJson(
        jsonDecode(jsonEncode(geometry.toJson())) as Map<String, dynamic>,
      );

      expect(decoded, geometry);
    });

    test('path round-trips every op kind', () {
      const geometry = GeometryPath(specs: [
        MoveTo(0, 0),
        LineTo(1, 0),
        CubicTo(1, 0.5, 0.5, 1, 0, 1),
        ClosePath(),
      ]);

      final decoded = GeometryRef.fromJson(
        jsonDecode(jsonEncode(geometry.toJson())) as Map<String, dynamic>,
      ) as GeometryPath;

      expect(decoded, geometry);
      expect(decoded.specs, hasLength(4));
    });

    test('legacy preserves the original shapeType', () {
      final decoded = GeometryRef.fromJson(
        jsonDecode(jsonEncode(const GeometryLegacy('arrow').toJson()))
            as Map<String, dynamic>,
      );

      expect(decoded, const GeometryLegacy('arrow'));
    });

    test('every legacy shapeType maps to a preset id', () {
      for (final legacy in const [
        'rect',
        'roundRect',
        'circle',
        'ellipse',
        'triangle',
        'star',
        'line',
        'arrow',
      ]) {
        expect(
          LegacyShapeMapping.presetFor(legacy),
          isNotNull,
          reason: '$legacy should map to a preset',
        );
      }
    });

    test('an unknown geometry kind degrades to the rect preset', () {
      final decoded = GeometryRef.fromJson(const {'k': 'nurbs'});

      expect(decoded, isA<GeometryPreset>());
      expect((decoded as GeometryPreset).id, GeometryPreset.rectangle);
    });
  });

  group('Element v2 fields', () {
    test('round-trip carries hyperlink, effect, fill and geometry', () {
      final shape = ShapeElement(
        id: 'shape-1',
        shapeType: 'rect',
        hyperlink: 'https://example.com',
        effect: const OuterShadow(blur: 6),
        fillOverride: const GradientFill(stops: [
          GradientStop(position: 0, colorHex: '#000000'),
          GradientStop(position: 1, colorHex: '#FFFFFF'),
        ]),
        geometry: const GeometryPreset(id: 'roundRect'),
      );

      final decoded = roundTrip(shape);

      expect(decoded.hyperlink, 'https://example.com');
      expect(decoded.effect, const OuterShadow(blur: 6));
      expect(decoded.fillOverride, isA<GradientFill>());
      expect(decoded.geometry, const GeometryPreset(id: 'roundRect'));
    });

    test('a legacy payload missing v2 keys loads with defaults', () {
      final decoded = Element.fromJson(const {
        'id': 'shape-legacy',
        'type': 'shape',
        'shapeType': 'circle',
        'boundingBox': [10, 20, 30, 40],
      });

      expect(decoded.hyperlink, isNull);
      expect(decoded.effect, const NoEffect());
      expect(decoded.fillOverride, isNull);
      expect(decoded.geometry, isNull);
      expect(decoded.effectiveFill, isA<SolidFill>());
    });

    test('fillOverride wins over the flat colour for painting', () {
      final shape = ShapeElement(
        id: 'shape-2',
        shapeType: 'rect',
        fillColorHex: '#FF0000',
        fillOverride: const SolidFill(colorHex: '#00FF00'),
      );

      expect((shape.effectiveFill as SolidFill).colorHex, '#00FF00');
      expect(shape.fillColorHex, '#FF0000');
    });

    test('a slide-jump hyperlink exposes its target id', () {
      final shape = ShapeElement(
        id: 'shape-3',
        shapeType: 'rect',
        hyperlink: 'slide:abc-123',
      );

      expect(shape.linksToSlide, isTrue);
      expect(shape.linkedSlideId, 'abc-123');
    });
  });

  group('TextElement', () {
    test('legacy constructor produces one run and legacy getters agree', () {
      final element = TextElement.plain(
        id: 'text-1',
        text: 'Hello',
        fontSize: 24,
        fontFamily: 'Georgia',
        fontWeightValue: 700,
        isItalic: true,
        horizontalAlignment: 'center',
      );

      expect(element.runs, hasLength(1));
      expect(element.text, 'Hello');
      expect(element.fontSize, 24);
      expect(element.fontFamily, 'Georgia');
      expect(element.fontWeightValue, 700);
      expect(element.isItalic, isTrue);
      expect(element.horizontalAlignment, 'center');
      expect(element.hasMixedStyles, isFalse);
    });

    test('rich runs round-trip and report mixed styles', () {
      final element = TextElement(
        id: 'text-2',
        runs: const [
          TextRun(text: 'plain '),
          TextRun(text: 'bold', style: RunStyle(fontWeight: 700)),
        ],
        paragraphStyle: const ParagraphStyle(
          align: ParagraphStyle.alignJustify,
          bullet: BulletConfig.character('•'),
          level: 2,
        ),
        autofit: const AutofitConfig(
          mode: AutofitConfig.modeShrink,
          fontScale: 0.625,
        ),
      );

      final decoded = roundTrip(element);

      expect(decoded.runs, hasLength(2));
      expect(decoded.text, 'plain bold');
      expect(decoded.hasMixedStyles, isTrue);
      expect(decoded.paragraphStyle.align, ParagraphStyle.alignJustify);
      expect(decoded.paragraphStyle.bullet!.char, '•');
      expect(decoded.paragraphStyle.level, 2);
      expect(decoded.autofit.fontScale, 0.625);
      expect(decoded.effectiveFontSize, 10);
    });

    test('toJson also emits the flat legacy keys', () {
      final json = TextElement(
        id: 'text-3',
        runs: const [TextRun(text: 'Body', style: RunStyle(fontSize: 20))],
      ).toJson();

      expect(json['runs'], isA<List>());
      expect(json['text'], 'Body');
      expect(json['fontSize'], 20);
      expect(json['horizontalAlignment'], 'left');
    });

    test('a v1 payload with no runs array upgrades to a single run', () {
      final decoded = Element.fromJson(const {
        'id': 'text-legacy',
        'type': 'text',
        'text': 'From v1',
        'fontSize': 18,
        'fontFamily': 'Inter',
        'fontWeightValue': 600,
        'isItalic': false,
        'horizontalAlignment': 'right',
      }) as TextElement;

      expect(decoded.runs, hasLength(1));
      expect(decoded.text, 'From v1');
      expect(decoded.fontSize, 18);
      expect(decoded.fontWeightValue, 600);
      expect(decoded.horizontalAlignment, 'right');
    });

    test('an unusable runs array falls back to the flat keys', () {
      // Regression guard: an empty or malformed runs array must not produce an
      // element with no text at all.
      final decoded = Element.fromJson(const {
        'id': 'text-corrupt',
        'type': 'text',
        'runs': [],
        'text': 'Recovered',
        'fontSize': 14,
      }) as TextElement;

      expect(decoded.text, 'Recovered');
      expect(decoded.fontSize, 14);
    });

    test('copyWith with legacy typography applies to every run', () {
      final element = TextElement(
        id: 'text-4',
        runs: const [
          TextRun(text: 'a'),
          TextRun(text: 'b', style: RunStyle(fontWeight: 700)),
        ],
      );

      final updated = element.copyWith(fontFamily: 'Courier');

      expect(updated.runs.every((run) => run.style.fontFamily == 'Courier'),
          isTrue);
      expect(updated.text, 'ab');
    });

    test('copyWith with text collapses to a single run', () {
      final element = TextElement(
        id: 'text-5',
        runs: const [
          TextRun(text: 'a', style: RunStyle(fontSize: 30)),
          TextRun(text: 'b'),
        ],
      );

      final updated = element.copyWith(text: 'replaced');

      expect(updated.runs, hasLength(1));
      expect(updated.text, 'replaced');
      expect(updated.fontSize, 30);
    });

    test('mapRunStyles coalesces runs that become identical', () {
      final element = TextElement(
        id: 'text-6',
        runs: const [
          TextRun(text: 'a'),
          TextRun(text: 'b', style: RunStyle(fontWeight: 700)),
        ],
      );

      final flattened =
          element.mapRunStyles((style) => style.copyWith(fontWeight: 400));

      expect(flattened.runs, hasLength(1));
      expect(flattened.text, 'ab');
    });
  });

  group('TableElement', () {
    test('round-trips grid, cells, spans and styling', () {
      final table = TableElement(
        id: 'table-1',
        grid: TableGrid.uniform(columnCount: 3, rowCount: 2),
        rows: [
          [
            TableCell.text('a', gridSpan: 2),
            const TableCell(hMerge: 0),
            TableCell.text('c'),
          ],
          [
            TableCell.text(
              'd',
              fill: SolidFill(colorHex: '#EEEEEE'),
              borders: CellBorders.uniform(
                BorderStyle(width: 12700, colorHex: '#424242'),
              ),
            ),
            TableCell.text('e'),
            TableCell.text('f'),
          ],
        ],
        firstRow: true,
        bandRow: true,
      );

      final decoded = roundTrip(table);

      expect(decoded.rowCount, 2);
      expect(decoded.columnCount, 3);
      expect(decoded.cellAt(0, 0)!.gridSpan, 2);
      expect(decoded.cellAt(0, 1)!.isMergeContinuation, isTrue);
      expect(decoded.cellAt(1, 0)!.fill, isA<SolidFill>());
      expect(decoded.cellAt(1, 0)!.borders!.top!.colorHex, '#424242');
      expect(decoded.firstRow, isTrue);
      expect(decoded.bandRow, isTrue);
    });

    test('paintableCells skips merge continuations', () {
      final table = TableElement(
        id: 'table-2',
        grid: TableGrid.uniform(columnCount: 2, rowCount: 1),
        rows: [
          [
            TableCell.text('anchor', gridSpan: 2),
            const TableCell(hMerge: 0),
          ],
        ],
      );

      expect(table.paintableCells.length, 1);
      expect(table.paintableCells.first.cell.text, 'anchor');
    });

    test('withMergeMarkers marks the cells an anchor covers', () {
      final table = TableElement.empty(
        id: 'table-3',
        columnCount: 3,
        rowCount: 3,
      ).copyWith(rows: [
        [
          TableCell.text('big', rowSpan: 2, gridSpan: 2),
          const TableCell(),
          const TableCell(),
        ],
        [const TableCell(), const TableCell(), const TableCell()],
        [const TableCell(), const TableCell(), const TableCell()],
      ]).withMergeMarkers();

      expect(table.cellAt(0, 1)!.hMerge, 0);
      expect(table.cellAt(1, 0)!.vMerge, 0);
      expect(table.cellAt(1, 1)!.isMergeContinuation, isTrue);
      expect(table.cellAt(2, 2)!.isMergeContinuation, isFalse);
    });

    test('an irregular grid is normalized rather than rejected', () {
      final decoded = Element.fromJson({
        'id': 'table-ragged',
        'type': 'table',
        'grid': TableGrid.uniform(columnCount: 2, rowCount: 2).toJson(),
        'cells': [
          [TableCell.text('a').toJson()],
          [
            TableCell.text('b').toJson(),
            TableCell.text('c').toJson(),
            TableCell.text('d').toJson(),
          ],
        ],
      }) as TableElement;

      expect(decoded.isRectangular, isTrue);
      expect(decoded.columnCount, 3);
      expect(decoded.cellAt(0, 2)!.text, isEmpty);
    });

    test('a span below one is clamped so layout stays positive', () {
      final cell = TableCell.fromJson(const {'rs': 0, 'gs': -4});

      expect(cell.rowSpan, 1);
      expect(cell.gridSpan, 1);
    });

    test('empty factory produces a rectangular table', () {
      final table =
          TableElement.empty(id: 'table-4', columnCount: 4, rowCount: 3);

      expect(table.isRectangular, isTrue);
      expect(table.rows.every((row) => row.length == 4), isTrue);
      expect(table.grid.totalWidth, greaterThan(0));
    });
  });

  group('ChartElement', () {
    test('round-trips type, categories, series and legend', () {
      final chart = ChartElement(
        id: 'chart-1',
        chartType: ChartType.column,
        categories: const ['Q1', 'Q2'],
        series: const [
          ChartSeries(name: 'Revenue', values: [12.4, 15.1]),
          ChartSeries(name: 'Cost', values: [8.1, 9.4], colorHex: '#FF7043'),
        ],
        legendPos: ChartElement.legendRight,
        showValueLabels: true,
      );

      final decoded = roundTrip(chart);

      expect(decoded.chartType, ChartType.column);
      expect(decoded.categories, ['Q1', 'Q2']);
      expect(decoded.series, hasLength(2));
      expect(decoded.series.last.colorHex, '#FF7043');
      expect(decoded.legendPos, ChartElement.legendRight);
      expect(decoded.showValueLabels, isTrue);
      expect(decoded.maxValue, 15.1);
      expect(decoded.minValue, 8.1);
    });

    test('series mutation helpers return updated copies', () {
      final chart = ChartElement(
        id: 'chart-2',
        chartType: ChartType.line,
        series: const [ChartSeries(name: 'A', values: [1, 2])],
      );

      final added =
          chart.withAddedSeries(const ChartSeries(name: 'B', values: [3, 4]));
      expect(added.seriesCount, 2);

      final replaced = added.withSeriesAt(
        0,
        const ChartSeries(name: 'A2', values: [9]),
      );
      expect(replaced.series.first.name, 'A2');

      final removed = replaced.withoutSeriesAt(0);
      expect(removed.seriesCount, 1);
      expect(removed.series.single.name, 'B');
    });

    test('an out-of-range series index leaves the chart untouched', () {
      final chart = ChartElement(id: 'chart-3', chartType: ChartType.pie);

      expect(chart.withoutSeriesAt(5).seriesCount, 0);
      expect(
        chart.withSeriesAt(2, const ChartSeries(name: 'x')).seriesCount,
        0,
      );
    });

    test('categoryAt synthesises a label when the deck supplied fewer', () {
      final chart = ChartElement(
        id: 'chart-4',
        chartType: ChartType.bar,
        categories: const ['only'],
        series: const [ChartSeries(name: 'S', values: [1, 2, 3])],
      );

      expect(chart.categoryAt(0), 'only');
      expect(chart.categoryAt(2), '3');
      expect(chart.pointCount, 3);
    });

    test('circular types report that they render one series', () {
      expect(ChartType.pie.isCircular, isTrue);
      expect(ChartType.pie.supportsMultipleSeries, isFalse);
      expect(ChartType.column.isCartesian, isTrue);
    });

    test('an unknown legend position degrades to bottom', () {
      final decoded = Element.fromJson(const {
        'id': 'chart-legend',
        'type': 'chart',
        'ct': 'line',
        'lp': 'diagonal',
      }) as ChartElement;

      expect(decoded.legendPos, ChartElement.legendBottom);
    });

    test('an empty chart reports no data instead of throwing', () {
      final chart = ChartElement(id: 'chart-5', chartType: ChartType.area);

      expect(chart.hasData, isFalse);
      expect(chart.maxValue, 0);
      expect(chart.minValue, 0);
    });
  });

  group('SmartArtElement', () {
    test('round-trips a nested node tree', () {
      final diagram = SmartArtElement(
        id: 'dgm-1',
        layoutId: SmartArtLayoutId.hierarchy,
        nodes: const [
          SmartArtNode(
            text: 'Root',
            children: [
              SmartArtNode(text: 'Child A'),
              SmartArtNode(text: 'Child B', colorHex: '#7E57C2'),
            ],
          ),
        ],
        fallback: FallbackStrategy.groupShapes,
      );

      final decoded = roundTrip(diagram);

      expect(decoded.layoutId, SmartArtLayoutId.hierarchy);
      expect(decoded.nodes.single.children, hasLength(2));
      expect(decoded.nodeCount, 3);
      expect(decoded.depth, 2);
      expect(decoded.flattenedNodes.map((node) => node.text),
          ['Root', 'Child A', 'Child B']);
      expect(decoded.fallback, FallbackStrategy.groupShapes);
    });

    test('matrix caps the nodes it renders at four', () {
      final diagram = SmartArtElement(
        id: 'dgm-2',
        layoutId: SmartArtLayoutId.matrix,
        nodes: const [
          SmartArtNode(text: '1'),
          SmartArtNode(text: '2'),
          SmartArtNode(text: '3'),
          SmartArtNode(text: '4'),
          SmartArtNode(text: '5'),
        ],
      );

      expect(diagram.renderableNodes, hasLength(4));
      expect(SmartArtLayoutId.matrix.fixedNodeCount, 4);
    });

    test('catalogue ids map onto native layouts', () {
      expect(
        SmartArtLayoutId.fromCatalogueId(
          'urn:microsoft.com/office/officeart/2005/8/layout/hierarchy1',
        ),
        SmartArtLayoutId.hierarchy,
      );
      expect(
        SmartArtLayoutId.fromCatalogueId('.../layout/chevron2'),
        SmartArtLayoutId.process,
      );
      expect(SmartArtLayoutId.fromCatalogueId('.../layout/gear3'), isNull);
    });

    test('an empty diagram reports zero depth', () {
      final diagram =
          SmartArtElement(id: 'dgm-3', layoutId: SmartArtLayoutId.list);

      expect(diagram.isEmpty, isTrue);
      expect(diagram.depth, 0);
      expect(diagram.nodeCount, 0);
    });
  });

  group('SlideSize', () {
    test('default is 16:9 at 1600x900', () {
      const size = SlideSize();

      expect(size.width, 1600);
      expect(size.height, 900);
      expect(size.isWidescreen, isTrue);
    });

    test('standard is 4:3', () {
      const size = SlideSize.standard();

      expect(size.aspectRatio, closeTo(4 / 3, 0.001));
      expect(size.isWidescreen, isFalse);
    });

    test('a non-positive dimension falls back to the default', () {
      final decoded = SlideSize.fromJson(const {'w': 0, 'h': -10});

      expect(decoded, const SlideSize());
    });
  });

  group('ThemeSlots', () {
    test('round-trips scheme maps and exposes accents in order', () {
      const theme = ThemeSlots(
        clrScheme: {
          'dk1': '#101014',
          'accent1': '#7C4DFF',
          'accent2': '#00E5FF',
        },
        fontScheme: {'major': 'Georgia', 'minor': 'Inter'},
      );

      final decoded = ThemeSlots.fromJson(
        jsonDecode(jsonEncode(theme.toJson())) as Map<String, dynamic>,
      );

      expect(decoded, theme);
      expect(decoded.accents, ['#7C4DFF', '#00E5FF']);
      expect(decoded.majorFont, 'Georgia');
      expect(decoded.colorFor('dk1'), '#101014');
    });

    test('declares the twelve OOXML colour slots', () {
      expect(ThemeSlots.colorSlotNames, hasLength(12));
      expect(ThemeSlots.colorSlotNames, contains('folHlink'));
    });
  });

  group('TransitionField', () {
    test('round-trips type, direction and duration', () {
      const transition = TransitionField(
        type: TransitionType.push,
        direction: 'l',
        durationMs: 700,
      );

      final decoded = TransitionField.fromJson(
        jsonDecode(jsonEncode(transition.toJson())) as Map<String, dynamic>,
      );

      expect(decoded, transition);
      expect(decoded.type.usesDirection, isTrue);
    });

    test('an unknown direction is dropped', () {
      final decoded =
          TransitionField.fromJson(const {'ty': 'wipe', 'dir': 'inward'});

      expect(decoded.type, TransitionType.wipe);
      expect(decoded.direction, isNull);
    });

    test('maps OOXML tag names both ways', () {
      expect(TransitionType.fromOoxmlTagName('pull'), TransitionType.reveal);
      expect(TransitionType.fromOoxmlTagName('morph'), TransitionType.morph);
      expect(TransitionType.fromOoxmlTagName('flip'), TransitionType.none);
      expect(TransitionType.fade.ooxmlTagName, 'fade');
      expect(TransitionType.none.ooxmlTagName, isNull);
    });
  });

  group('PlaceholderType', () {
    test('maps OOXML types both ways', () {
      expect(PlaceholderType.fromOoxml('ctrTitle'), PlaceholderType.centerTitle);
      expect(PlaceholderType.fromOoxml('sldNum'), PlaceholderType.slideNumber);
      expect(PlaceholderType.centerTitle.ooxmlType, 'ctrTitle');
    });

    test('an unknown type becomes object so the element survives', () {
      expect(PlaceholderType.fromOoxml('sidebar'), PlaceholderType.object);
    });

    test('furniture placeholders are not content', () {
      expect(PlaceholderType.title.isContent, isTrue);
      expect(PlaceholderType.footer.isContent, isFalse);
      expect(PlaceholderType.slideNumber.isContent, isFalse);
    });
  });

  group('Slide v2 fields', () {
    test('round-trips transition and placeholder map', () {
      final slide = Slide(
        id: 'slide-1',
        title: 'One',
        elements: [TextElement.plain(id: 'text-1', text: 'Title')],
        transition: const TransitionField(
          type: TransitionType.fade,
          durationMs: 700,
        ),
        placeholderMap: const {'text-1': PlaceholderType.title},
      );

      final decoded = Slide.fromJson(
        jsonDecode(jsonEncode(slide.toJson())) as Map<String, dynamic>,
      );

      expect(decoded.transition.type, TransitionType.fade);
      expect(decoded.transition.durationMs, 700);
      expect(decoded.placeholderFor('text-1'), PlaceholderType.title);
      expect(decoded.elementForPlaceholder(PlaceholderType.title)!.id, 'text-1');
    });

    test('the legacy morph flag still wins over the transition field', () {
      final slide = Slide(
        id: 'slide-2',
        title: 'Two',
        elements: const [],
        morphTransition: true,
        morphDurationMs: 320,
        transition: const TransitionField(type: TransitionType.wipe),
      );

      expect(slide.effectiveTransition.type, TransitionType.morph);
      expect(slide.effectiveTransition.durationMs, 320);
    });

    test('removing an element drops its placeholder entry', () {
      final slide = Slide(
        id: 'slide-3',
        title: 'Three',
        elements: [TextElement.plain(id: 'text-1', text: 'x')],
        placeholderMap: {'text-1': PlaceholderType.body},
      );

      slide.removeElement('text-1');

      expect(slide.placeholderMap, isEmpty);
    });

    test('a v1 slide loads with no transition and no placeholders', () {
      final decoded = Slide.fromJson(const {
        'id': 'slide-legacy',
        'title': 'Legacy',
        'elements': [],
      });

      expect(decoded.transition.isNone, isTrue);
      expect(decoded.placeholderMap, isEmpty);
    });
  });

  group('Presentation v2 fields', () {
    test('round-trips slide size and theme', () {
      final deck = Presentation(
        id: 'deck-1',
        title: 'Deck',
        slides: [],
        slideSize: const SlideSize.standard(),
        theme: const ThemeSlots(clrScheme: {'accent1': '#7C4DFF'}),
      );

      final decoded = Presentation.fromJson(
        jsonDecode(jsonEncode(deck.toJson())) as Map<String, dynamic>,
      );

      expect(decoded.slideSize, const SlideSize.standard());
      expect(decoded.theme!.colorFor('accent1'), '#7C4DFF');
      expect(decoded.stageWidth, 1200);
    });

    test('a v1 deck gets the 16:9 default and no theme', () {
      final decoded = Presentation.fromJson(const {
        'id': 'deck-legacy',
        'title': 'Legacy',
        'slides': [],
      });

      expect(decoded.slideSize, const SlideSize());
      expect(decoded.theme, isNull);
    });
  });

  group('ElementType', () {
    test('v2 types are appended so legacy name-based JSON stays valid', () {
      expect(ElementType.values.first, ElementType.text);
      expect(ElementType.values.indexOf(ElementType.group), 6);
      expect(ElementType.table.index, 7);
      expect(ElementType.chart.index, 8);
      expect(ElementType.smartArt.index, 9);
    });
  });
}
