/// The OOXML `ST_ShapeType` preset catalogue (ECMA-376 Part 1, §20.6).
///
/// The importer accepts any preset id it meets and the exporter writes the id
/// verbatim, so nothing in the engine validates names. This catalogue exists so
/// callers — the shape picker and the MCP `list_geometry_presets` tool — can
/// offer valid names instead of leaving authors to guess.
abstract final class GeometryPresets {
  /// Every preset id, in the order the specification lists them.
  static const List<String> all = [
    // Rectangles.
    'rect', 'roundRect', 'round1Rect', 'round2SameRect', 'round2DiagRect',
    'snip1Rect', 'snip2Rect', 'snipRoundRect', 'flowChartProcess',
    // Basic shapes.
    'ellipse', 'triangle', 'rtTriangle', 'diamond', 'parallelogram',
    'trapezoid', 'nonIsoscelesTrapezoid', 'pentagon', 'hexagon', 'heptagon',
    'octagon', 'decagon', 'dodecagon', 'pie', 'chord', 'teardrop', 'teardropRot',
    // Symbols.
    'plus', 'mathPlus', 'mathMinus', 'mathMultiply', 'mathDivide',
    'mathEqual', 'mathNotEqual', 'plaque', 'can', 'cube', 'bevel', 'donut',
    'noSmoking', 'blockArc', 'smileyFace', 'verticalScroll', 'horizontalScroll',
    'wave', 'doubleWave', 'irregularSeal1', 'irregularSeal2', 'foldedCorner',
    'frame', 'halfFrame', 'corner', 'diagStripe', 'chord', 'pieWedge',
    'leftBracket', 'rightBracket', 'leftBrace', 'rightBrace', 'bracketPair',
    'bracePair', 'straightConnector1', 'bentConnector2', 'bentConnector3',
    'bentConnector4', 'bentConnector5', 'curvedConnector2', 'curvedConnector3',
    'curvedConnector4', 'curvedConnector5', 'callout1', 'callout2', 'callout3',
    'accentCallout1', 'accentCallout2', 'accentCallout3', 'borderCallout1',
    'borderCallout2', 'borderCallout3', 'accentBorderCallout1',
    'accentBorderCallout2', 'accentBorderCallout3', 'wedgeRectCallout',
    'wedgeRoundRectCallout', 'wedgeEllipseCallout', 'cloudCallout',
    'cloud', 'ribbon', 'ribbon2', 'ellipseRibbon', 'ellipseRibbon2',
    'leftCircularArrow', 'leftRightCircularArrow',
    'circularArrow', 'flowChartOffpageConnector', 'leftArrow', 'upArrow',
    'rightArrow', 'downArrow', 'leftRightArrow', 'upDownArrow', 'quadArrow',
    'leftUpArrow', 'bentUpArrow', 'curvedRightArrow', 'uturnArrow',
    'leftArrowCallout', 'upArrowCallout', 'rightArrowCallout',
    'downArrowCallout', 'leftRightArrowCallout', 'upDownArrowCallout',
    'quadArrowCallout', 'bentArrow', 'uturnArrow', 'circularArrow',
    'leftCircularArrow', 'stripe', 'notchedRightArrow', 'pentagon',
    'chevron', 'homePlate', 'chevron', 'rightArrowCallout', 'plus',
    // Flowchart.
    'flowChartProcess', 'flowChartDecision', 'flowChartInputOutput',
    'flowChartPredefinedProcess', 'flowChartInternalStorage',
    'flowChartDocument', 'flowChartMultidocument', 'flowChartTerminator',
    'flowChartPreparation', 'flowChartManualInput', 'flowChartManualOperation',
    'flowChartConnector', 'flowChartPunchedCard', 'flowChartData',
    'flowChartDelay', 'flowChartSort', 'flowChartExtraction', 'flowChartMerge',
    'flowChartOfflineStorage', 'flowChartOnlineStorage', 'flowChartMagneticDisk',
    'flowChartMagneticDrum', 'flowChartMagneticTape', 'flowChartMagneticTape2',
    'flowChartStorage', 'flowChartAlternateProcess', 'flowChartOffpageConnector',
    // Line shapes.
    'line', 'straightConnector1', 'bentConnector2', 'bentConnector3',
    'bentConnector4', 'bentConnector5', 'curvedConnector2', 'curvedConnector3',
    'curvedConnector4', 'curvedConnector5', 'curveUp', 'curveDown',
    'arcUp', 'arcDown', 'leftCircularArrow', 'arcLeftUp', 'arcLeftDown',
    'arcLeft', 'arcRight', 'arcRightUp', 'arcRightDown', 'circularArrow',
    // Stars and banners.
    'star4', 'star5', 'star6', 'star7', 'star8', 'star10', 'star12',
    'star16', 'star24', 'star32', 'upArrowCallout', 'starburst1', 'starburst2',
    'ribbon2', 'verticalScroll', 'horizontalScroll', 'wave', 'doubleWave',
    // 3-D effects.
    'cube', 'bevel', 'bevelRotatedSmall', 'frame3d', 'frame3dRotated',
    'cube3dTop', 'cube3dFront', 'cube3dRight', 'cube3dLeft', 'cube3dBack',
    'cube3dBottom', 'cube3dTopOff1', 'cube3dTopOff2', 'cube3dTopOff3',
    'cube3dFrontOff1', 'cube3dFrontOff2', 'cube3dRightOff1', 'cube3dRightOff2',
    'cube3dRightOff3', 'cube3dLeftOff1', 'cube3dLeftOff2', 'cube3dBackOff1',
    'cube3dLeftOff3', 'cube3dBackOff2', 'cube3dBottomOff1', 'cube3dBottomOff2',
    // Stacked shapes.
    'can', 'cube', 'lightningBolt', 'heart', 'sun', 'moon', 'smileyFace',
    'noSmoking', 'blockArc', 'donut', 'irregularSeal1', 'irregularSeal2',
    // Arrows.
    'leftArrowCallout', 'swooshArrow', 'circularArrow', 'notchedRightArrow',
    'foldedCorner', 'uturnArrow', 'leftUpArrow', 'bentArrow',
    'curvedRightArrow', 'curvedLeftArrow', 'curvedUpArrow', 'curvedDownArrow',
    'stripedRightArrow', 'notchedRightArrow',
    // Penalties.
    'irregularSeal1', 'irregularSeal2', 'lightningBolt',
  ];

  static final Set<String> _lookup = all.toSet();

  /// Whether [id] is a known preset name.
  static bool isKnown(String id) => _lookup.contains(id);

  /// Presets whose [id] contains [filter], case-insensitively.
  static List<String> matching(String filter) {
    if (filter.isEmpty) return all;
    final needle = filter.toLowerCase();
    return [for (final id in all) if (id.toLowerCase().contains(needle)) id];
  }

  /// Presets grouped by the families a shape picker shows as sections.
  static Map<String, List<String>> get grouped {
    const families = ['rect', 'flowChart', 'star', 'arrow', 'callout', 'cube', 'seal', 'connector', 'scroll', 'brace', 'bracket'];
    final out = <String, List<String>>{};
    for (final id in all) {
      final family = families.firstWhere(id.startsWith, orElse: () => 'other');
      out.putIfAbsent(family, () => []).add(id);
    }
    return out;
  }
}