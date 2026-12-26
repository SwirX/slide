import 'package:slide/document/models/deck/placeholder_type.dart';
import 'package:slide/ooxml/src/package/pptx_package.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';
import 'package:slide/ooxml/src/units/unit_converter.dart';
import 'package:xml/xml.dart';

/// A placeholder's resolved geometry and identity, gathered from wherever in
/// the slide-layout-master chain first supplies each property.
class PlaceholderSpec {
  const PlaceholderSpec({
    required this.type,
    required this.sourcePartName,
    this.idx,
    this.boundingBox,
    this.rotation,
  });

  final PlaceholderType type;

  /// The `idx` attribute, which is how a layout body placeholder is matched to
  /// its master counterpart when the type alone is ambiguous.
  final int? idx;

  /// Stage-space box in logical pixels, or null when no ancestor positioned it.
  final List<double>? boundingBox;
  final double? rotation;

  /// Which part supplied the winning geometry, recorded so a fidelity report
  /// can explain an unexpected position.
  final String sourcePartName;
}

/// Resolves a slide's placeholders against its layout and master.
///
/// A slide placeholder usually carries only its type and a reference; its
/// position and size come from the matching placeholder on the layout, and the
/// layout's from the master. This walks slide, then layout, then master, and
/// takes the first geometry it finds, so a slide that overrides a box wins and
/// one that omits it inherits.
class PlaceholderChain {
  PlaceholderChain._(this._specs);

  final Map<String, PlaceholderSpec> _specs;

  static PlaceholderChain build(
    PptxPackage package, {
    required String slidePartName,
    String? layoutPartName,
    String? masterPartName,
  }) {
    // Gathered master-first so nearer levels overwrite; the slide wins.
    final specs = <String, PlaceholderSpec>{};

    void gather(String? partName) {
      if (partName == null || !package.hasPart(partName)) return;
      final tree = _shapeTree(package.readPartAsXml(partName));
      if (tree == null) return;
      for (final sp in tree.childrenNamed('sp')) {
        final ph = _placeholder(sp);
        if (ph == null) continue;
        final resolved = _readSpec(sp, ph, partName);
        if (resolved == null) continue;
        final key = _key(resolved.type, resolved.idx);
        final existing = specs[key];
        // Merge: keep an already-found geometry when a nearer level omits it,
        // but let the nearer level's own geometry take over.
        specs[key] = _merge(existing, resolved);
      }
    }

    gather(masterPartName);
    gather(layoutPartName);
    gather(slidePartName);

    return PlaceholderChain._(specs);
  }

  /// The spec for a type, optionally disambiguated by [idx].
  PlaceholderSpec? lookup(PlaceholderType type, {int? idx}) {
    final exact = _specs[_key(type, idx)];
    if (exact != null) return exact;
    // Fall back to any spec of the type when idx did not match.
    for (final spec in _specs.values) {
      if (spec.type == type) return spec;
    }
    return null;
  }

  List<PlaceholderSpec> all() => _specs.values.toList();

  static PlaceholderSpec _merge(
    PlaceholderSpec? existing,
    PlaceholderSpec nearer,
  ) {
    if (existing == null) return nearer;
    return PlaceholderSpec(
      type: nearer.type,
      idx: nearer.idx ?? existing.idx,
      boundingBox: nearer.boundingBox ?? existing.boundingBox,
      rotation: nearer.rotation ?? existing.rotation,
      sourcePartName:
          nearer.boundingBox != null ? nearer.sourcePartName : existing.sourcePartName,
    );
  }

  static PlaceholderSpec? _readSpec(
    XmlElement sp,
    XmlElement ph,
    String partName,
  ) {
    final type = PlaceholderType.fromOoxml(ph.attr('type'));
    final idxRaw = ph.attr('idx');
    final idx = idxRaw == null ? null : int.tryParse(idxRaw);

    final xfrm = sp
        .childNamed('spPr')
        ?.childNamed('xfrm');
    List<double>? box;
    double? rotation;
    if (xfrm != null) {
      final off = xfrm.childNamed('off');
      final ext = xfrm.childNamed('ext');
      if (off != null && ext != null) {
        box = [
          UnitConverter.emuToPx(off.intAttr('x')),
          UnitConverter.emuToPx(off.intAttr('y')),
          UnitConverter.emuToPx(ext.intAttr('cx')),
          UnitConverter.emuToPx(ext.intAttr('cy')),
        ];
      }
      final rot = xfrm.attr('rot');
      if (rot != null) rotation = UnitConverter.rotToDeg(int.tryParse(rot) ?? 0);
    }

    return PlaceholderSpec(
      type: type,
      idx: idx,
      boundingBox: box,
      rotation: rotation,
      sourcePartName: partName,
    );
  }

  /// The `p:ph` element inside a shape's non-visual properties, if any.
  static XmlElement? _placeholder(XmlElement sp) => sp
      .childNamed('nvSpPr')
      ?.childNamed('nvPr')
      ?.childNamed('ph');

  static XmlElement? _shapeTree(XmlDocument document) {
    // slide/layout/master all wrap their shapes in cSld/spTree.
    return document.rootElement.childNamed('cSld')?.childNamed('spTree');
  }

  /// A type plus idx is the OOXML placeholder identity. Body placeholders share
  /// a type and are told apart by idx; singletons like title have no idx.
  static String _key(PlaceholderType type, int? idx) =>
      idx == null ? type.name : '${type.name}#$idx';
}
