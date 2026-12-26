import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/chart/chart_series.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/table/table_cell.dart';
import 'package:slide/document/models/table/table_element.dart';
import 'package:slide/document/models/table/table_grid.dart';
import 'package:slide/document/models/text/text_run.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/mcp/mcp_state.dart';

/// Dispatches every MCP tool call to a handler that mutates [state].
Object? dispatchTool(McpState state, String tool, Map<String, dynamic> args) {
  return switch (tool) {
    'create_presentation' => _create(state, args),
    'load_presentation' => _load(state, args),
    'get_state' => _getState(state),
    'save_presentation' => _save(state, args),
    'add_slide' => _addSlide(state, args),
    'remove_slide' => _removeSlide(state, args),
    'add_text' => _addText(state, args),
    'add_shape' => _addShape(state, args),
    'add_image' => _addImage(state, args),
    'add_table' => _addTable(state, args),
    'add_chart' => _addChart(state, args),
    'delete_element' => _deleteElement(state, args),
    'set_slide_background' => _setBackground(state, args),
    'set_slide_notes' => _setNotes(state, args),
    'set_theme' => _setTheme(state, args),
    'update_element' => _updateElement(state, args),
    'export_pptx' => _exportPptx(state, args),
    'import_pptx' => _importPptx(state, args),
    _ => throw ArgumentError('Unknown tool: $tool'),
  };
}

// ----------------------------------------------------------------- helpers

String _ts() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

int _slideIndex(McpState state, String id) {
  final i = state.presentation!.slides.indexWhere((s) => s.id == id);
  if (i < 0) throw ArgumentError('Unknown slide $id');
  return i;
}

int _elementIndex(Slide slide, String id) {
  final i = slide.elements.indexWhere((e) => e.id == id);
  if (i < 0) throw ArgumentError('Unknown element $id');
  return i;
}

void _replaceSlide(McpState state, int index, Slide updated) {
  final p = state.presentation!;
  final slides = List<Slide>.from(p.slides);
  slides[index] = updated;
  state.replace(
    Presentation(
      id: p.id,
      title: p.title,
      slides: slides,
      author: p.author,
      description: p.description,
      slideSize: p.slideSize,
      theme: p.theme,
      version: p.version,
      customCurves: p.customCurves,
    ),
    state.filePath,
  );
}

// ------------------------------------------------------------------- state

Object? _create(McpState state, Map<String, dynamic> args) {
  final title = args['title'] as String? ?? 'Untitled';
  state.replace(
    Presentation(
      id: 'pres-${_ts()}',
      title: title,
      slides: [],
    ),
    null,
  );
  return {'title': title, 'slideCount': 0};
}

Object? _load(McpState state, Map<String, dynamic> args) {
  final path = args['path'] as String? ?? '';
  final ext = path.split('.').last.toLowerCase();
  if (ext == 'pptx') {
    throw ArgumentError('Use import_pptx for .pptx files.');
  }
  // Read the file via DeckBundleCodec for .sldeck
  // This is an async call — handle it in the caller.
  throw UnimplementedError('Async load — wire in server');
}

Map<String, dynamic> _getState(McpState state) {
  final p = state.presentation;
  if (p == null) return {'presentation': null};
  return {
    'presentation': {
      'id': p.id,
      'title': p.title,
      'slideCount': p.slides.length,
      'width': p.slideSize.width,
      'height': p.slideSize.height,
    },
    'slides': [
      for (final s in p.slides)
        {
          'id': s.id,
          'title': s.title,
          'elementCount': s.elements.length,
          'backgroundColorHex': s.backgroundColorHex,
          'notes': s.notes,
        },
    ],
  };
}

Object? _save(McpState state, Map<String, dynamic> args) =>
    throw UnimplementedError('Async save — wire in server');

// ----------------------------------------------------------------- slides

Object? _addSlide(McpState state, Map<String, dynamic> args) {
  state.requirePresentation();
  final title = args['title'] as String? ?? 'Slide ${state.presentation!.slides.length + 1}';
  final slide = Slide(id: 'slide-${_ts()}', title: title, elements: []);
  final p = state.presentation!;
  state.replace(
    Presentation(
      id: p.id,
      title: p.title,
      slides: [...p.slides, slide],
      author: p.author,
      description: p.description,
      slideSize: p.slideSize,
      theme: p.theme,
      version: p.version,
      customCurves: p.customCurves,
    ),
    state.filePath,
  );
  return {'id': slide.id, 'title': slide.title};
}

Object? _removeSlide(McpState state, Map<String, dynamic> args) {
  state.requirePresentation();
  final slideId = args['slideId'] as String? ?? '';
  final p = state.presentation!;
  final filtered = p.slides.where((s) => s.id != slideId).toList();
  if (filtered.length == p.slides.length) {
    throw ArgumentError('No slide with id $slideId');
  }
  state.replace(
    Presentation(
      id: p.id,
      title: p.title,
      slides: filtered,
      author: p.author,
      description: p.description,
      slideSize: p.slideSize,
      theme: p.theme,
      version: p.version,
      customCurves: p.customCurves,
    ),
    state.filePath,
  );
  return {'removed': slideId};
}

// --------------------------------------------------------------- elements

Object? _addText(McpState state, Map<String, dynamic> args) {
  state.requirePresentation();
  final slideId = args['slideId'] as String? ?? '';
  final text = args['text'] as String? ?? '';
  final index = _slideIndex(state, slideId);
  final slide = state.presentation!.slides[index];
  final el = TextElement(
    id: 'txt-${_ts()}',
    runs: [TextRun(text: text)],
    boundingBox: [
      (args['x'] as num?)?.toDouble() ?? 50,
      (args['y'] as num?)?.toDouble() ?? 50,
      (args['width'] as num?)?.toDouble() ?? 400,
      (args['height'] as num?)?.toDouble() ?? 60,
    ],
  );
  _replaceSlide(
    state,
    index,
    Slide(id: slide.id, title: slide.title, elements: [...slide.elements, el]),
  );
  return {'id': el.id, 'type': 'text', 'text': text};
}

Object? _addShape(McpState state, Map<String, dynamic> args) {
  state.requirePresentation();
  final slideId = args['slideId'] as String? ?? '';
  final geometry = args['geometry'] as String? ?? 'rect';
  final index = _slideIndex(state, slideId);
  final slide = state.presentation!.slides[index];
  final el = ShapeElement(
    id: 'shp-${_ts()}',
    shapeType: geometry,
    boundingBox: [
      (args['x'] as num?)?.toDouble() ?? 50,
      (args['y'] as num?)?.toDouble() ?? 50,
      (args['width'] as num?)?.toDouble() ?? 200,
      (args['height'] as num?)?.toDouble() ?? 200,
    ],
    fillColorHex: args['fillColorHex'] as String? ?? '#2196F3',
  );
  _replaceSlide(
    state,
    index,
    Slide(id: slide.id, title: slide.title, elements: [...slide.elements, el]),
  );
  return {'id': el.id, 'type': 'shape', 'geometry': geometry};
}

Object? _addImage(McpState state, Map<String, dynamic> args) {
  state.requirePresentation();
  final slideId = args['slideId'] as String? ?? '';
  final path = args['path'] as String? ?? '';
  final index = _slideIndex(state, slideId);
  final el = ImageElement(
    id: 'img-${_ts()}',
    imageUrl: path,
    boundingBox: [
      (args['x'] as num?)?.toDouble() ?? 50,
      (args['y'] as num?)?.toDouble() ?? 50,
      (args['width'] as num?)?.toDouble() ?? 300,
      (args['height'] as num?)?.toDouble() ?? 200,
    ],
  );
  _replaceSlide(
    state,
    index,
    Slide(id: state.presentation!.slides[index].id,
          title: state.presentation!.slides[index].title,
          elements: [...state.presentation!.slides[index].elements, el]),
  );
  return {'id': el.id, 'type': 'image', 'path': path};
}

Object? _addTable(McpState state, Map<String, dynamic> args) {
  state.requirePresentation();
  final slideId = args['slideId'] as String? ?? '';
  final rows = (args['rows'] as num?)?.toInt() ?? 2;
  final columns = (args['columns'] as num?)?.toInt() ?? 3;
  final index = _slideIndex(state, slideId);
  final slide = state.presentation!.slides[index];
  final cells = List.generate(
    rows,
    (r) => List.generate(columns, (c) => TableCell.text('Cell ${r + 1},${c + 1}')),
  );
  final el = TableElement(
    id: 'tbl-${_ts()}',
    grid: TableGrid(columns: List.generate(columns, (_) => GridCol()), rows: List.generate(rows, (_) => GridRow())),
    rows: cells,
    boundingBox: [50, 50, columns * 150.0, rows * 50.0],
  );
  _replaceSlide(
    state,
    index,
    Slide(id: slide.id, title: slide.title, elements: [...slide.elements, el]),
  );
  return {'id': el.id, 'type': 'table', 'rows': rows, 'columns': columns};
}

Object? _addChart(McpState state, Map<String, dynamic> args) {
  state.requirePresentation();
  final slideId = args['slideId'] as String? ?? '';
  final index = _slideIndex(state, slideId);
  final chartTypeStr = args['chartType'] as String? ?? 'column';
  final chartType = switch (chartTypeStr) {
    'bar' => ChartType.bar,
    'line' => ChartType.line,
    'pie' => ChartType.pie,
    _ => ChartType.column,
  };
  final seriesData = args['series'] as List<dynamic>? ?? [];
  final series = [
    for (final s in seriesData)
      ChartSeries(
        name: s['name'] as String? ?? 'Series',
        values: [for (final v in s['values'] as List<dynamic>? ?? []) (v as num).toDouble()],
      ),
  ];
  final el = ChartElement(
    id: 'cht-${_ts()}',
    chartType: chartType,
    categories: [for (final c in args['categories'] as List<dynamic>? ?? []) c as String],
    series: series,
    boundingBox: const [100, 100, 500, 300],
  );
  _replaceSlide(
    state,
    index,
    Slide(id: state.presentation!.slides[index].id,
          title: state.presentation!.slides[index].title,
          elements: [...state.presentation!.slides[index].elements, el]),
  );
  return {'id': el.id, 'type': 'chart', 'chartType': chartTypeStr};
}

Object? _deleteElement(McpState state, Map<String, dynamic> args) {
  state.requirePresentation();
  final slideId = args['slideId'] as String? ?? '';
  final elementId = args['elementId'] as String? ?? '';
  final sIndex = _slideIndex(state, slideId);
  final slide = state.presentation!.slides[sIndex];
  final eIndex = _elementIndex(slide, elementId);
  final newElements = List<Element>.from(slide.elements)..removeAt(eIndex);
  _replaceSlide(
    state,
    sIndex,
    Slide(id: slide.id, title: slide.title, elements: newElements),
  );
  return {'deleted': elementId};
}

Object? _setBackground(McpState state, Map<String, dynamic> args) {
  state.requirePresentation();
  final slideId = args['slideId'] as String? ?? '';
  final color = args['colorHex'] as String? ?? '#FFFFFF';
  final index = _slideIndex(state, slideId);
  final slide = state.presentation!.slides[index];
  slide.backgroundColorHex = color;
  state.replace(state.presentation!, state.filePath); // notify listeners if any
  return {'set': color};
}

Object? _setNotes(McpState state, Map<String, dynamic> args) {
  state.requirePresentation();
  final slideId = args['slideId'] as String? ?? '';
  final notes = args['notes'] as String? ?? '';
  final index = _slideIndex(state, slideId);
  final slide = state.presentation!.slides[index];
  slide.notes = notes;
  state.replace(state.presentation!, state.filePath);
  return {'slideId': slideId};
}

Object? _setTheme(McpState state, Map<String, dynamic> args) {
  state.requirePresentation();
  // Theme editing is a work in progress — acknowledge the call.
  return {'received': true};
}

Object? _updateElement(McpState state, Map<String, dynamic> args) {
  state.requirePresentation();
  // Placeholder for future property-level editing.
  return {'updated': args['elementId']};
}

Object? _exportPptx(McpState state, Map<String, dynamic> args) =>
    throw UnimplementedError('Async export — wire in server');

Object? _importPptx(McpState state, Map<String, dynamic> args) =>
    throw UnimplementedError('Async import — wire in server');
