import 'dart:io';

import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/table/table_element.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ooxml/src/export/sp_pr_writer.dart';
import 'package:slide/ooxml/src/export/table_writer.dart';
import 'package:slide/ooxml/src/export/text_writer.dart';
import 'package:slide/ooxml/src/export/xml_writer.dart';
import 'package:slide/ooxml/src/import/import_result.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';

/// Per-slide relationship bookkeeping collected while writing elements.
///
/// Media parts (images, charts) are registered here with their relationship id
/// and content so the exporter can emit the part and the slide rels together.
/// Image part names come from a shared [MediaRegistry] so a path reused across
/// slides maps to exactly one `ppt/media` part.
class SlideRelContext {
  SlideRelContext([MediaRegistry? media]) : _media = media ?? MediaRegistry();

  final MediaRegistry _media;

  /// Next `cNvPr` id (1 is the shape-tree root).
  int nextId = 2;

  /// Relationship id for the slide layout — always rId1.
  final List<({String id, String type, String target})> rels = [];

  /// Charts emitted on this slide with their absolute part names.
  final List<({ChartElement chart, String partName})> charts = [];

  /// Image file paths in rel order.
  final List<String> imagePaths = [];

  String nextRId(int number) => 'rId$number';

  /// Image rel targets are `../media/imageN.ext`; called by the picture
  /// writer before the part exists.
  String addImage(String filePath) {
    final partName = _media.register(filePath);
    final fileName = partName.split('/').last;
    final rId = nextRId(rels.length + 2);
    rels.add((
      id: rId,
      type: Ooxml.imageRelationship,
      target: '../media/$fileName',
    ));
    imagePaths.add(filePath);
    return rId;
  }

  String chartRef(ChartElement chart) {
    final number = charts.length + 1;
    final partName = 'ppt/charts/chart$number.xml';
    charts.add((chart: chart, partName: partName));
    final rId = nextRId(rels.length + 2);
    rels.add((
      id: rId,
      type: Ooxml.chartRelationship,
      target: '../charts/chart$number.xml',
    ));
    return rId;
  }
}

/// Maps image paths to `ppt/media` part names, deduplicated package-wide.
class MediaRegistry {
  final Map<String, String> _byPath = {};

  String register(String path) {
    final cached = _byPath[path];
    if (cached != null) return cached;
    final ext = path.split('.').last.toLowerCase();
    final name = 'ppt/media/image${_byPath.length + 1}.$ext';
    _byPath[path] = name;
    return name;
  }

  Iterable<String> get paths => _byPath.keys;
}

/// Dispatches a model element to its OOXML XML fragment and records image/
/// chart relationships in [ctx].
String writeElement(
  Element element,
  SlideRelContext ctx,
  List<ImportWarning> warnings,
) {
  return switch (element) {
    TextElement() => _writeText(element, ctx),
    ShapeElement() => _writeShape(element, ctx),
    ImageElement() => _writeImage(element, ctx, warnings),
    TableElement() => _writeTable(element, ctx),
    ChartElement() => _writeChart(element, ctx),
    GroupElement() => _writeGroup(element, ctx, warnings),
    _ => '',
  };
}

String _writeText(TextElement text, SlideRelContext ctx) {
  final id = ctx.nextId++;
  final spPr = el('p:spPr', children: [
    xfrm(box: text.boundingBox, rotation: text.rotation),
    '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>',
    fillXml(text.fillOverride, text.fillColorHex),
    strokeXml(text.strokeColorHex, text.strokeWidth),
    effectXml(text.effect),
  ]);
  final txBodyEl = txBody(
    text.runs,
    text.paragraphStyle,
    autofit: text.autofit,
    verticalAlignment: text.verticalAlignment,
  );
  return el('p:sp', children: [
    nvSpPr(id, text.name ?? 'TextBox $id'),
    spPr,
    txBodyEl,
  ]);
}

String _writeShape(ShapeElement shape, SlideRelContext ctx) {
  final id = ctx.nextId++;
  return el('p:sp', children: [
    nvSpPr(id, shape.name ?? 'Shape $id'),
    el('p:spPr', children: [
      xfrm(box: shape.boundingBox, rotation: shape.rotation),
      geometry(shape.geometry),
      fillXml(shape.fillOverride, shape.fillColorHex),
      strokeXml(shape.strokeColorHex, shape.strokeWidth),
      effectXml(shape.effect),
    ]),
  ]);
}

String _writeImage(
  ImageElement image,
  SlideRelContext ctx,
  List<ImportWarning> warnings,
) {
  final id = ctx.nextId++;
  final file = File(image.imageUrl);
  if (!file.existsSync() || image.imageSource != ImageSource.file) {
    warnings.add(ImportWarning(
      feature: 'export.image.missing',
      severity: ImportSeverity.degraded,
      message: 'image ${image.id} could not be embedded (file missing)',
      elementId: image.id,
    ));
    return '';
  }
  final rId = ctx.addImage(file.path);

  final cropXml = _srcRect(image.crop);
  return el('p:pic', children: [
    el('p:nvPicPr', children: [
      el('p:cNvPr',
          attrs: {'id': id.toString(), 'name': image.name ?? 'Picture $id'}),
      el('p:cNvPicPr', children: ['<a:picLocks noChangeAspect="1"/>']),
      '<p:nvPr/>',
    ]),
    el('p:blipFill', children: [
      el('a:blip', attrs: {'r:embed': rId}),
      if (cropXml.isNotEmpty) cropXml,
      '<a:stretch><a:fillRect/></a:stretch>',
    ]),
    el('p:spPr', children: [
      xfrm(box: image.boundingBox, rotation: image.rotation),
      '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>',
    ]),
  ]);
}

String _srcRect(ImageCrop crop) {
  if (crop.isEmpty) return '';
  return el('a:srcRect', attrs: {
    'l': (crop.left * 100000).round().toString(),
    't': (crop.top * 100000).round().toString(),
    'r': (crop.right * 100000).round().toString(),
    'b': (crop.bottom * 100000).round().toString(),
  });
}

String _writeTable(TableElement table, SlideRelContext ctx) {
  final id = ctx.nextId++;
  return el('p:graphicFrame', children: [
    nvGfPr(id, table.name ?? 'Table $id'),
    xfrm(box: table.boundingBox, rotation: table.rotation),
    el('a:graphic', children: [
      el('a:graphicData', attrs: {
        'uri': 'http://schemas.openxmlformats.org/drawingml/2006/table',
      }, children: [
        tableXml(table),
      ]),
    ]),
  ]);
}

String _writeChart(ChartElement chart, SlideRelContext ctx) {
  final id = ctx.nextId++;
  final rId = ctx.chartRef(chart);
  return el('p:graphicFrame', children: [
    nvGfPr(id, chart.name ?? 'Chart ${chart.id}'),
    xfrm(box: chart.boundingBox, rotation: chart.rotation),
    el('a:graphic', children: [
      el('a:graphicData', attrs: {
        'uri': 'http://schemas.openxmlformats.org/drawingml/2006/chart',
      }, children: [
        el('c:chart', attrs: {'r:id': rId}, children: const []),
      ]),
    ]),
  ]);
}

String _writeGroup(GroupElement group, SlideRelContext ctx,
    List<ImportWarning> warnings) {
  final childrenXml = group.elements
      .map((e) => writeElement(e, ctx, warnings))
      .where((s) => s.isNotEmpty)
      .toList();
  final id = ctx.nextId++;
  // Group extents are in the parent box's coordinate space; children carry
  // their own offsets, so the child box equals the parent for v1 export.
  return el('p:grpSp', children: [
    el('p:nvGrpSpPr', children: [
      el('p:cNvPr', attrs: {'id': id.toString(), 'name': group.name ?? 'Group $id'}),
      '<p:cNvGrpSpPr/>',
      '<p:nvPr/>',
    ]),
    el('p:grpSpPr', children: [
      xfrmWithChild(box: group.boundingBox, childBox: group.boundingBox),
    ]),
    ...childrenXml,
  ]);
}

String nvSpPr(int id, String name) {
  return el('p:nvSpPr', children: [
    el('p:cNvPr', attrs: {'id': id.toString(), 'name': name}),
    '<p:cNvSpPr/>',
    '<p:nvPr/>',
  ]);
}

String nvGfPr(int id, String name) {
  return el('p:nvGraphicFramePr', children: [
    el('p:cNvPr', attrs: {'id': id.toString(), 'name': name}),
    '<p:cNvGraphicFramePr/>',
    '<p:nvPr/>',
  ]);
}