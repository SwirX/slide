import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/geometry/geometry_ref.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/paint/fill_model.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ooxml/src/import/chart_reader.dart';
import 'package:slide/ooxml/src/import/import_result.dart';
import 'package:slide/ooxml/src/import/media_extractor.dart';
import 'package:slide/ooxml/src/import/shape_properties_reader.dart';
import 'package:slide/ooxml/src/import/table_reader.dart';
import 'package:slide/ooxml/src/import/text_body_reader.dart';
import 'package:slide/ooxml/src/package/pptx_package.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';
import 'package:slide/ooxml/src/theme/theme_resolver.dart';
import 'package:xml/xml.dart';

/// Turns the shapes in a slide's shape tree into model elements.
///
/// Dispatches on the OOXML element kind: `sp` (shape or text box), `pic`
/// (picture), `graphicFrame` (table or chart), `grpSp` (group), `cxnSp`
/// (connector). Everything shares the [ShapePropertiesReader] so geometry and
/// paint resolve identically.
class ShapeTreeReader {
  ShapeTreeReader({
    required this.package,
    required this.theme,
    required this.media,
    required this.slidePartName,
  })  : _shapeProps = ShapePropertiesReader(theme),
        _textReader = TextBodyReader(theme),
        _tableReader = TableReader(theme),
        _chartReader = ChartReader(theme);

  final PptxPackage package;
  final ThemeResolver theme;
  final MediaExtractor media;
  final String slidePartName;

  final ShapePropertiesReader _shapeProps;
  final TextBodyReader _textReader;
  final TableReader _tableReader;
  final ChartReader _chartReader;

  int _idCounter = 0;

  /// Reads every top-level shape into elements, in document order (which is
  /// paint order, bottom first).
  List<Element> readShapes(
    XmlElement spTree, {
    required ImportReport report,
  }) {
    final elements = <Element>[];
    for (final child in spTree.childElements) {
      final element = _readShape(child, report: report);
      if (element != null) elements.add(element);
    }
    return elements;
  }

  Element? _readShape(XmlElement node, {required ImportReport report}) {
    switch (node.name.local) {
      case 'sp':
        return _readSp(node, report: report);
      case 'pic':
        return _readPicture(node, report: report);
      case 'graphicFrame':
        return _readGraphicFrame(node, report: report);
      case 'grpSp':
        return _readGroup(node, report: report);
      case 'cxnSp':
        return _readConnector(node, report: report);
      default:
        return null;
    }
  }

  String _nextId(String prefix) =>
      '$prefix-${_idCounter++}-${slidePartName.hashCode.toRadixString(36)}';

  /// A `sp` is either a text box or an auto-shape; the presence of drawn
  /// geometry plus fill decides which the model uses.
  Element? _readSp(XmlElement sp, {required ImportReport report}) {
    final spPr = sp.childNamed('spPr');
    if (spPr == null) return null;

    final id = _nextId('sp');
    final transform = _shapeProps.readTransform(spPr);
    final box = transform?.box ?? const [50, 50, 200, 100];
    final geometry = _shapeProps.readGeometry(spPr, report: report, elementId: id);
    final fill = _shapeProps.readFill(spPr, report: report, elementId: id);
    final stroke = _shapeProps.readStroke(spPr);
    final effect = _shapeProps.readEffect(spPr, report: report, elementId: id);
    final name = sp.childNamed('nvSpPr')?.childNamed('cNvPr')?.attr('name');
    final hyperlink = _hyperlink(sp.childNamed('nvSpPr')?.childNamed('cNvPr'));

    final txBody = sp.childNamed('txBody');
    final hasText = txBody != null &&
        txBody.descendAll('t').any((t) => t.innerText.isNotEmpty);

    // A shape with real preset/custom geometry becomes a ShapeElement; a plain
    // rectangle that only holds text becomes a TextElement.
    final isDrawnShape = geometry is GeometryPreset &&
            geometry.id != 'rect' ||
        geometry is GeometryPath ||
        (fill != null && fill is! SolidFill) ||
        (fill is SolidFill && !fill.isTransparent && !hasText);

    if (hasText && !isDrawnShape) {
      final body = _textReader.read(txBody, report: report, elementId: id);
      return TextElement(
        id: id,
        runs: body.runs,
        paragraphStyle: body.paragraphStyle,
        autofit: body.autofit,
        verticalAlignment: body.verticalAlignment,
        boundingBox: box,
        rotation: transform?.rotationDegrees ?? 0,
        fillColorHex: body.runs.first.style.colorHex ?? '#111318',
        name: name,
        hyperlink: hyperlink,
        effect: effect,
      );
    }

    return ShapeElement(
      id: id,
      shapeType: _legacyShapeType(geometry),
      boundingBox: box,
      rotation: transform?.rotationDegrees ?? 0,
      fillColorHex: fill is SolidFill ? fill.colorHex : '#2196F3',
      strokeColorHex: stroke.colorHex,
      strokeWidth: stroke.width,
      name: name,
      hyperlink: hyperlink,
      effect: effect,
      fillOverride: fill is SolidFill ? null : fill,
      geometry: geometry,
    );
  }

  Element? _readPicture(XmlElement pic, {required ImportReport report}) {
    final spPr = pic.childNamed('spPr');
    final id = _nextId('pic');
    final transform = spPr == null ? null : _shapeProps.readTransform(spPr);
    final box = transform?.box ?? const [50, 50, 300, 200];

    final blip = pic.childNamed('blipFill')?.childNamed('blip');
    final embedId = blip?.relId();
    String? imagePath;
    if (embedId != null) {
      final rels = package.rels(slidePartName);
      final target = rels.absoluteTargetOf(embedId);
      if (target != null) {
        imagePath = media.extract(target);
        if (imagePath == null) {
          report.degraded(
            'picture.media.missing',
            'a picture referenced media that could not be extracted',
            elementId: id,
          );
        }
      }
    }

    final crop = _readCrop(pic.childNamed('blipFill'));
    final name = pic.childNamed('nvPicPr')?.childNamed('cNvPr')?.attr('name');

    return ImageElement(
      id: id,
      imageUrl: imagePath ?? '',
      imageSource: ImageSource.file,
      crop: crop,
      boundingBox: box,
      rotation: transform?.rotationDegrees ?? 0,
      name: name,
    );
  }

  ImageCrop _readCrop(XmlElement? blipFill) {
    final srcRect = blipFill?.childNamed('srcRect');
    if (srcRect == null) return const ImageCrop();
    return ImageCrop(
      left: srcRect.intAttr('l') / 100000,
      top: srcRect.intAttr('t') / 100000,
      right: srcRect.intAttr('r') / 100000,
      bottom: srcRect.intAttr('b') / 100000,
    );
  }

  Element? _readGraphicFrame(XmlElement frame, {required ImportReport report}) {
    final graphicData = frame
        .childNamed('graphic')
        ?.childNamed('graphicData');
    if (graphicData == null) return null;

    final uri = graphicData.attr('uri') ?? '';
    final id = _nextId('gf');

    // Frame transform lives on p:xfrm, not spPr.
    final xfrm = frame.childNamed('xfrm');
    List<double> box = const [50, 50, 600, 300];
    if (xfrm != null) {
      final off = xfrm.childNamed('off');
      final ext = xfrm.childNamed('ext');
      if (off != null && ext != null) {
        box = [
          _emu(off.intAttr('x')),
          _emu(off.intAttr('y')),
          _emu(ext.intAttr('cx')),
          _emu(ext.intAttr('cy')),
        ];
      }
    }

    if (uri.contains('table')) {
      final tbl = graphicData.childNamed('tbl');
      if (tbl != null) {
        return _tableReader.read(tbl, id: id, boundingBox: box, report: report);
      }
    }
    if (uri.contains('chart')) {
      final chart = graphicData.childNamed('chart');
      final relId = chart?.relId();
      if (relId != null) {
        final target = package.rels(slidePartName).absoluteTargetOf(relId);
        if (target != null) {
          final element = _chartReader.read(
            package,
            chartPartName: target,
            id: id,
            boundingBox: box,
            report: report,
          );
          if (element != null) return element;
        }
      }
    }
    // The frame carries an extension or a plot type outside the supported set;
    // record it so the fidelity report shows it was seen.
    report.degraded(
      'graphicFrame.unsupported',
      'a $uri graphic frame is not yet imported',
      elementId: id,
    );
    return null;
  }

  Element? _readGroup(XmlElement grp, {required ImportReport report}) {
    final children = <Element>[];
    for (final child in grp.childElements) {
      if (child.name.local == 'nvGrpSpPr' ||
          child.name.local == 'grpSpPr') {
        continue;
      }
      final element = _readShape(child, report: report);
      if (element != null) children.add(element);
    }
    if (children.isEmpty) return null;

    final grpSpPr = grp.childNamed('grpSpPr');
    final xfrm = grpSpPr?.childNamed('xfrm');
    List<double> box = const [50, 50, 400, 300];
    if (xfrm != null) {
      final off = xfrm.childNamed('off');
      final ext = xfrm.childNamed('ext');
      if (off != null && ext != null) {
        box = [
          _emu(off.intAttr('x')),
          _emu(off.intAttr('y')),
          _emu(ext.intAttr('cx')),
          _emu(ext.intAttr('cy')),
        ];
      }
    }

    return GroupElement(
      id: _nextId('grp'),
      elements: children,
      boundingBox: box,
    );
  }

  Element? _readConnector(XmlElement cxn, {required ImportReport report}) {
    final spPr = cxn.childNamed('spPr');
    if (spPr == null) return null;
    final id = _nextId('cxn');
    final transform = _shapeProps.readTransform(spPr);
    final stroke = _shapeProps.readStroke(spPr);
    final geometry = _shapeProps.readGeometry(spPr, report: report, elementId: id);

    return ShapeElement(
      id: id,
      shapeType: 'line',
      boundingBox: transform?.box ?? const [50, 50, 200, 2],
      rotation: transform?.rotationDegrees ?? 0,
      fillColorHex: stroke.colorHex ?? '#111318',
      strokeColorHex: stroke.colorHex ?? '#111318',
      strokeWidth: stroke.width == 0 ? 2 : stroke.width,
      geometry: geometry,
    );
  }

  String? _hyperlink(XmlElement? cNvPr) {
    final click = cNvPr?.childNamed('hlinkClick');
    if (click == null) return null;
    final relId = click.relId();
    if (relId == null) return null;
    final rels = package.rels(slidePartName);
    if (rels.isExternal(relId)) return rels.targetOf(relId);
    // An internal link points at another slide part; store as slide:<part>.
    final target = rels.absoluteTargetOf(relId);
    return target == null ? null : 'slide:$target';
  }

  String _legacyShapeType(GeometryRef? geometry) {
    if (geometry is GeometryPreset) {
      return switch (geometry.id) {
        'ellipse' => 'circle',
        'triangle' => 'triangle',
        'star5' || 'star4' || 'star6' => 'star',
        'rightArrow' || 'leftArrow' => 'arrow',
        'line' => 'line',
        _ => 'rect',
      };
    }
    if (geometry is GeometryLegacy) return geometry.shapeType;
    return 'rect';
  }

  double _emu(int value) => value / 9525;
}
