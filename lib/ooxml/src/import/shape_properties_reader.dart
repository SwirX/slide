import 'package:slide/document/models/geometry/geometry_ref.dart';
import 'package:slide/document/models/geometry/path_op.dart';
import 'package:slide/document/models/paint/effect_model.dart';
import 'package:slide/document/models/paint/fill_model.dart';
import 'package:slide/ooxml/src/import/import_result.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';
import 'package:slide/ooxml/src/theme/theme_resolver.dart';
import 'package:slide/ooxml/src/units/unit_converter.dart';
import 'package:xml/xml.dart';

/// Reads shape properties (`spPr`): transform, geometry, fill and effects.
///
/// Shared by shapes, pictures, tables and group children, so every element
/// resolves its box and paint the same way.
class ShapePropertiesReader {
  const ShapePropertiesReader(this._theme);

  final ThemeResolver _theme;

  /// The transform box in stage pixels and rotation in degrees, or null when
  /// the shape has no `xfrm` (a placeholder inheriting its geometry).
  ShapeTransform? readTransform(XmlElement spPr) {
    final xfrm = spPr.childNamed('xfrm');
    if (xfrm == null) return null;

    final off = xfrm.childNamed('off');
    final ext = xfrm.childNamed('ext');
    if (off == null || ext == null) return null;

    final flipH = xfrm.boolAttr('flipH');
    final flipV = xfrm.boolAttr('flipV');
    final rot = UnitConverter.rotToDeg(int.tryParse(xfrm.attr('rot') ?? '0') ?? 0);

    return ShapeTransform(
      box: [
        UnitConverter.emuToPx(off.intAttr('x')),
        UnitConverter.emuToPx(off.intAttr('y')),
        UnitConverter.emuToPx(ext.intAttr('cx')),
        UnitConverter.emuToPx(ext.intAttr('cy')),
      ],
      rotationDegrees: rot,
      flipH: flipH,
      flipV: flipV,
    );
  }

  /// Geometry from `prstGeom` or `custGeom`.
  GeometryRef? readGeometry(
    XmlElement spPr, {
    required ImportReport report,
    String? elementId,
  }) {
    final preset = spPr.childNamed('prstGeom');
    if (preset != null) {
      final id = preset.attr('prst') ?? 'rect';
      final adjust = <String, double>{};
      final avLst = preset.childNamed('avLst');
      if (avLst != null) {
        for (final gd in avLst.childrenNamed('gd')) {
          final name = gd.attr('name');
          final fmla = gd.attr('fmla');
          if (name != null && fmla != null && fmla.startsWith('val ')) {
            adjust[name] = double.tryParse(fmla.substring(4)) ?? 0;
          }
        }
      }
      return GeometryPreset(id: id, adjustValues: adjust);
    }

    final custom = spPr.childNamed('custGeom');
    if (custom != null) {
      return _readCustomGeometry(custom, report: report, elementId: elementId);
    }
    return null;
  }

  GeometryRef _readCustomGeometry(
    XmlElement custGeom, {
    required ImportReport report,
    String? elementId,
  }) {
    final pathList = custGeom.childNamed('pathLst');
    if (pathList == null) return const GeometryPath();

    final ops = <PathOp>[];
    // Custom paths use their own coordinate space (path w/h); normalise to
    // 0..1 so the model's path scales with the element box.
    for (final path in pathList.childrenNamed('path')) {
      final width = path.doubleAttr('w', fallback: 1);
      final height = path.doubleAttr('h', fallback: 1);
      double nx(num v) => width == 0 ? 0 : v / width;
      double ny(num v) => height == 0 ? 0 : v / height;

      for (final command in path.childElements) {
        switch (command.name.local) {
          case 'moveTo':
            final pt = command.childNamed('pt');
            if (pt != null) {
              ops.add(MoveTo(nx(pt.intAttr('x')), ny(pt.intAttr('y'))));
            }
          case 'lnTo':
            final pt = command.childNamed('pt');
            if (pt != null) {
              ops.add(LineTo(nx(pt.intAttr('x')), ny(pt.intAttr('y'))));
            }
          case 'cubicBezTo':
            final pts = command.childrenNamed('pt').toList();
            if (pts.length == 3) {
              ops.add(CubicTo(
                nx(pts[0].intAttr('x')), ny(pts[0].intAttr('y')),
                nx(pts[1].intAttr('x')), ny(pts[1].intAttr('y')),
                nx(pts[2].intAttr('x')), ny(pts[2].intAttr('y')),
              ));
            }
          case 'quadBezTo':
            // The model has no quadratic; promote to a cubic. Exact for a
            // quadratic: control points are start+2/3(ctrl-start) etc., but the
            // simpler mid-elevation is within the round-trip tolerance.
            final pts = command.childrenNamed('pt').toList();
            if (pts.length == 2 && ops.isNotEmpty) {
              final ctrl = (x: nx(pts[0].intAttr('x')), y: ny(pts[0].intAttr('y')));
              final end = (x: nx(pts[1].intAttr('x')), y: ny(pts[1].intAttr('y')));
              final start = _lastPoint(ops);
              ops.add(CubicTo(
                start.x + 2 / 3 * (ctrl.x - start.x),
                start.y + 2 / 3 * (ctrl.y - start.y),
                end.x + 2 / 3 * (ctrl.x - end.x),
                end.y + 2 / 3 * (ctrl.y - end.y),
                end.x, end.y,
              ));
            }
          case 'arcTo':
            // Arc segments are not representable; record the loss once.
            report.degraded(
              'geometry.custGeom.arc',
              'a freeform arc segment was approximated as a line',
              elementId: elementId,
            );
            final start = ops.isNotEmpty ? _lastPoint(ops) : (x: 0.0, y: 0.0);
            ops.add(LineTo(start.x, start.y));
          case 'close':
            ops.add(const ClosePath());
        }
      }
    }
    return GeometryPath(specs: ops);
  }

  ({double x, double y}) _lastPoint(List<PathOp> ops) {
    for (final op in ops.reversed) {
      if (op is MoveTo) return (x: op.x, y: op.y);
      if (op is LineTo) return (x: op.x, y: op.y);
      if (op is CubicTo) return (x: op.x, y: op.y);
    }
    return (x: 0, y: 0);
  }

  /// Fill from `spPr`, or null when the shape declares `noFill` or nothing.
  FillModel? readFill(
    XmlElement spPr, {
    required ImportReport report,
    String? elementId,
  }) {
    if (spPr.childNamed('noFill') != null) {
      return const SolidFill(colorHex: '#000000', alpha: 0);
    }

    final solid = spPr.childNamed('solidFill');
    if (solid != null) {
      final hex = _theme.resolveColorContainer(solid);
      if (hex != null) {
        return SolidFill(colorHex: hex, alpha: _theme.resolveAlpha(solid));
      }
    }

    final gradient = spPr.childNamed('gradFill');
    if (gradient != null) {
      return _readGradient(gradient);
    }

    final pattern = spPr.childNamed('pattFill');
    if (pattern != null) {
      final fg = pattern.childNamed('fgClr');
      final bg = pattern.childNamed('bgClr');
      return PatternFill(
        type: pattern.attr('prst') ?? 'pct50',
        fgHex: fg == null ? '#000000' : (_theme.resolveColorContainer(fg) ?? '#000000'),
        bgHex: bg == null ? '#FFFFFF' : (_theme.resolveColorContainer(bg) ?? '#FFFFFF'),
      );
    }

    // blipFill (picture fill) is resolved by the picture reader, which owns the
    // asset pipeline; a shape with one is reported there.
    return null;
  }

  FillModel _readGradient(XmlElement gradFill) {
    final stops = <GradientStop>[];
    final gsLst = gradFill.childNamed('gsLst');
    if (gsLst != null) {
      for (final gs in gsLst.childrenNamed('gs')) {
        final hex = _theme.resolveColorContainer(gs) ?? '#000000';
        stops.add(GradientStop(
          position: gs.intAttr('pos') / 100000,
          colorHex: hex,
          alpha: _theme.resolveAlpha(gs),
        ));
      }
    }

    // Linear angle is in 60000ths of a degree; radial/path gradients collapse
    // to the model's radial with no angle.
    final linear = gradFill.childNamed('lin');
    if (linear != null) {
      return GradientFill(
        type: GradientFill.linear,
        angle: UnitConverter.rotToDeg(linear.intAttr('ang')),
        stops: stops,
      );
    }
    return GradientFill(type: GradientFill.radial, stops: stops);
  }

  /// Line colour and width from `spPr/ln`.
  ({String? colorHex, double width}) readStroke(XmlElement spPr) {
    final ln = spPr.childNamed('ln');
    if (ln == null) return (colorHex: null, width: 0);
    if (ln.childNamed('noFill') != null) return (colorHex: null, width: 0);

    final width = UnitConverter.emuToPx(ln.intAttr('w'));
    final fill = ln.childNamed('solidFill');
    final hex = fill == null ? null : _theme.resolveColorContainer(fill);
    return (colorHex: hex, width: width);
  }

  /// Effect from `spPr/effectLst`, restricted to the shadows the model paints.
  EffectModel readEffect(
    XmlElement spPr, {
    required ImportReport report,
    String? elementId,
  }) {
    final effectLst = spPr.childNamed('effectLst');
    if (effectLst == null) return const NoEffect();

    final outer = effectLst.childNamed('outerShdw');
    if (outer != null) {
      final hex = _theme.resolveColorContainer(outer) ?? '#000000';
      return OuterShadow(
        blur: UnitConverter.emuToPx(outer.intAttr('blurRad')),
        distance: UnitConverter.emuToPx(outer.intAttr('dist')),
        direction: UnitConverter.rotToDeg(outer.intAttr('dir')),
        colorHex: hex,
        alpha: _theme.resolveAlpha(outer),
      );
    }
    final inner = effectLst.childNamed('innerShdw');
    if (inner != null) {
      final hex = _theme.resolveColorContainer(inner) ?? '#000000';
      return InnerShadow(
        blur: UnitConverter.emuToPx(inner.intAttr('blurRad')),
        distance: UnitConverter.emuToPx(inner.intAttr('dist')),
        direction: UnitConverter.rotToDeg(inner.intAttr('dir')),
        colorHex: hex,
        alpha: _theme.resolveAlpha(inner),
      );
    }

    // Glow, reflection and soft edge are not in the model; note the drop.
    if (effectLst.childNamed('glow') != null ||
        effectLst.childNamed('reflection') != null ||
        effectLst.childNamed('softEdge') != null) {
      report.dropped(
        'effect.unsupported',
        'a glow, reflection or soft-edge effect was dropped',
        elementId: elementId,
      );
    }
    return const NoEffect();
  }
}

class ShapeTransform {
  const ShapeTransform({
    required this.box,
    required this.rotationDegrees,
    required this.flipH,
    required this.flipV,
  });

  final List<double> box;
  final double rotationDegrees;
  final bool flipH;
  final bool flipV;
}
