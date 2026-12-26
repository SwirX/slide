import 'package:slide/document/models/geometry/geometry_ref.dart';
import 'package:slide/document/models/geometry/path_op.dart';
import 'package:slide/document/models/paint/effect_model.dart';
import 'package:slide/document/models/paint/fill_model.dart';
import 'package:slide/ooxml/src/export/xml_writer.dart';

/// Emits `<a:xfrm>` for a shape's position, size and rotation.
String xfrm({
  required List<double> box,
  double rotation = 0,
  bool flipH = false,
  bool flipV = false,
}) {
  return el('a:xfrm', attrs: {
    if (rotation != 0) 'rot': rotDeg(rotation),
    if (flipH) 'flipH': '1',
    if (flipV) 'flipV': '1',
  }, children: [
    el('a:off', attrs: {'x': emu(box[0]), 'y': emu(box[1])}),
    el('a:ext', attrs: {'cx': emu(box[2]), 'cy': emu(box[3])}),
  ]);
}

/// Emits `<a:xfrm>` with child offsets for a group shape.
String xfrmWithChild({
  required List<double> box,
  required List<double> childBox,
}) {
  return el('a:xfrm', children: [
    el('a:off', attrs: {'x': emu(box[0]), 'y': emu(box[1])}),
    el('a:ext', attrs: {'cx': emu(box[2]), 'cy': emu(box[3])}),
    el('a:chOff', attrs: {'x': emu(childBox[0]), 'y': emu(childBox[1])}),
    el('a:chExt', attrs: {'cx': emu(childBox[2]), 'cy': emu(childBox[3])}),
  ]);
}

/// Emits `<a:prstGeom>` or `<a:custGeom>` from a [GeometryRef].
String geometry(GeometryRef? geometry) {
  if (geometry is GeometryPreset) return presetGeom(geometry);
  if (geometry is GeometryPath) return custGeom(geometry);
  if (geometry is GeometryLegacy) {
    final presetId = LegacyShapeMapping.presetFor(geometry.shapeType);
    if (presetId != null) {
      return presetGeom(GeometryPreset(id: presetId));
    }
  }
  return '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>';
}

/// `<a:prstGeom prst="..." ><a:avLst>` with optional adjust handles.
String presetGeom(GeometryPreset preset) {
  final gdElements = preset.adjustValues.entries
      .map((e) => el('a:gd', attrs: {
            'name': e.key,
            'fmla': 'val ${e.value.round()}',
          }))
      .toList();
  return el('a:prstGeom', attrs: {'prst': preset.id}, children: [
    el('a:avLst', children: gdElements),
  ]);
}

/// `<a:custGeom>` from normalized (0..1) path ops.
String custGeom(GeometryPath path) {
  // Standard path coordinate space: 100 000 units.
  const s = 100000.0;
  final cmds = <String>[];
  for (final op in path.specs) {
    switch (op) {
      case MoveTo(:final x, :final y):
        cmds.add(el('a:moveTo', children: [
          el('a:pt', attrs: {'x': (x * s).round().toString(),
            'y': (y * s).round().toString()}),
        ]));
      case LineTo(:final x, :final y):
        cmds.add(el('a:lnTo', children: [
          el('a:pt', attrs: {'x': (x * s).round().toString(),
            'y': (y * s).round().toString()}),
        ]));
      case CubicTo(:final x1, :final y1, :final x2, :final y2, :final x, :final y):
        cmds.add(el('a:cubicBezTo', children: [
          el('a:pt', attrs: {'x': (x1 * s).round().toString(),
            'y': (y1 * s).round().toString()}),
          el('a:pt', attrs: {'x': (x2 * s).round().toString(),
            'y': (y2 * s).round().toString()}),
          el('a:pt', attrs: {'x': (x * s).round().toString(),
            'y': (y * s).round().toString()}),
        ]));
      case ClosePath():
        cmds.add('<a:close/>');
    }
  }
  return el('a:custGeom', children: [
    el('a:pathLst', children: [
      el('a:path', attrs: {'w': s.round().toString(),
        'h': s.round().toString()}, children: cmds),
    ]),
  ]);
}

/// Emits a fill element inside `<p:spPr>` or `<p:tcPr>`.
String fillXml(FillModel? fillOverride, String fillColorHex) {
  if (fillOverride is GradientFill) return gradientFill(fillOverride);
  if (fillOverride is PatternFill) return patternFill(fillOverride);
  if (fillColorHex.isNotEmpty &&
      fillOverride != null &&
      fillOverride is SolidFill &&
      fillOverride.alpha <= 0) {
    return '<a:noFill/>';
  }
  if (fillColorHex.isEmpty || fillColorHex == 'none') return '<a:noFill/>';
  final alphaAttr = (fillOverride is SolidFill && fillOverride.alpha < 1)
      ? {'alpha': alphaPct(fillOverride.alpha)}
      : const <String, String>{};
  return el('a:solidFill', children: [
    el('a:srgbClr', attrs: {'val': hex6(fillColorHex), ...alphaAttr}),
  ]);
}

/// `<a:solidFill>` with optional alpha.
String solidFillXml(String hex, {double alpha = 1.0}) {
  final alphaAttr =
      alpha < 0.99 ? {'alpha': alphaPct(alpha)} : const <String, String>{};
  return el('a:solidFill', children: [
    el('a:srgbClr', attrs: {'val': hex6(hex), ...alphaAttr}),
  ]);
}

String gradientFill(GradientFill fill) {
  final gsElements = fill.stops.map((stop) => el('a:gs', attrs: {
        'pos': (stop.position * 100000).round().toString(),
      }, children: [
        solidFillXml(stop.colorHex, alpha: stop.alpha),
      ])).toList();
  return el('a:gradFill', children: [
    el('a:gsLst', children: gsElements),
    if (fill.type == GradientFill.linear)
      el('a:lin', attrs: {'ang': rotDeg(fill.angle)}),
  ]);
}

String patternFill(PatternFill fill) {
  return el('a:pattFill', attrs: {'prst': fill.type}, children: [
    el('a:fgClr', children: [srgbClr(fill.fgHex)]),
    el('a:bgClr', children: [srgbClr(fill.bgHex)]),
  ]);
}

/// `<a:ln>` stroke element.
String strokeXml(String? strokeColorHex, double strokeWidth) {
  if (strokeWidth <= 0) return '<a:ln><a:noFill/></a:ln>';
  final color = strokeColorHex ?? '#000000';
  return el('a:ln', attrs: {'w': (strokeWidth * 12700).round().toString()},
      children: [solidFillXml(color)]);
}

/// `<a:effectLst>` with shadow/glow.
String effectXml(EffectModel effect) {
  if (effect.isNoop) return '';
  if (effect is OuterShadow) {
    final solid = solidFillXml(effect.colorHex, alpha: effect.alpha);
    return el('a:effectLst', children: [
      el('a:outerShdw', attrs: {
        'blurRad': (effect.blur * 12700).round().toString(),
        'dist': (effect.distance * 12700).round().toString(),
        'dir': rotDeg(effect.direction),
        'algn': 'ctr',
        'rotWithShape': '0',
      }, children: [solid]),
    ]);
  }
  if (effect is InnerShadow) {
    final solid = solidFillXml(effect.colorHex, alpha: effect.alpha);
    return el('a:effectLst', children: [
      el('a:innerShdw', attrs: {
        'blurRad': (effect.blur * 12700).round().toString(),
        'dir': rotDeg(effect.direction),
      }, children: [solid]),
    ]);
  }
  return '';
}
