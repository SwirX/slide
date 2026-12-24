import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/deck/fallback_strategy.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/smartart/smart_art_node.dart';

/// The diagram layouts rendered natively.
///
/// OOXML defines well over a hundred `dgm` layouts. These six cover the ones
/// that appear in practice; everything else imports as grouped shapes, which is
/// what [SmartArtElement.fallback] records.
enum SmartArtLayoutId {
  list,
  process,
  cycle,
  hierarchy,
  pyramid,
  matrix;

  String get label => switch (this) {
        list => 'List',
        process => 'Process',
        cycle => 'Cycle',
        hierarchy => 'Hierarchy',
        pyramid => 'Pyramid',
        matrix => 'Matrix',
      };

  /// Whether the layout reads the node tree's nesting or only its top level.
  bool get usesHierarchy => this == hierarchy;

  /// Layouts that arrange nodes around a closed loop.
  bool get isCyclic => this == cycle;

  /// Fixed node count, when the layout has one. Matrix is always a 2x2 grid.
  int? get fixedNodeCount => this == matrix ? 4 : null;

  static SmartArtLayoutId fromName(String? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return SmartArtLayoutId.list;
  }

  /// Maps an OOXML layout catalogue id onto a native layout.
  ///
  /// Matching is by substring because the catalogue ids are long and versioned
  /// (`urn:microsoft.com/office/officeart/2005/8/layout/hierarchy1`).
  static SmartArtLayoutId? fromCatalogueId(String catalogueId) {
    final id = catalogueId.toLowerCase();
    if (id.contains('hierarchy') || id.contains('orgchart')) return hierarchy;
    if (id.contains('cycle') || id.contains('radial')) return cycle;
    if (id.contains('pyramid') || id.contains('funnel')) return pyramid;
    if (id.contains('matrix')) return matrix;
    if (id.contains('process') ||
        id.contains('chevron') ||
        id.contains('arrow')) {
      return process;
    }
    if (id.contains('list') || id.contains('block')) return list;
    return null;
  }
}

/// A SmartArt diagram.
class SmartArtElement extends Element {
  final SmartArtLayoutId layoutId;
  final List<SmartArtNode> nodes;

  /// What the importer did with a diagram outside the native layouts, so the
  /// fidelity report can name it.
  final FallbackStrategy fallback;

  SmartArtElement({
    required super.id,
    required this.layoutId,
    this.nodes = const [],
    this.fallback = FallbackStrategy.groupShapes,
    super.boundingBox = const [50, 50, 600, 400],
    super.rotation,
    super.cornerRadius,
    super.opacity,
    super.fillColorHex = '#2196F3',
    super.strokeColorHex,
    super.strokeWidth,
    super.name,
    super.anchorX,
    super.anchorY,
    super.hyperlink,
    super.effect,
    super.fillOverride,
    super.geometry,
  }) : super(type: ElementType.smartArt);

  bool get isEmpty => nodes.isEmpty;

  int get nodeCount =>
      nodes.fold<int>(0, (sum, node) => sum + node.subtreeSize);

  int get depth => nodes.isEmpty
      ? 0
      : nodes.map((node) => node.depth).reduce((a, b) => a > b ? a : b);

  /// Every node depth-first, which is the order the painters lay them out in.
  List<SmartArtNode> get flattenedNodes =>
      [for (final node in nodes) ...node.flattened];

  /// Nodes the current layout will actually draw. Matrix is fixed at four.
  List<SmartArtNode> get renderableNodes {
    final limit = layoutId.fixedNodeCount;
    if (limit == null) return nodes;
    return nodes.length <= limit ? nodes : nodes.sublist(0, limit);
  }

  SmartArtElement copyWith({
    SmartArtLayoutId? layoutId,
    List<SmartArtNode>? nodes,
    FallbackStrategy? fallback,
    List<double>? boundingBox,
    double? rotation,
    double? opacity,
    String? name,
  }) =>
      SmartArtElement(
        id: id,
        layoutId: layoutId ?? this.layoutId,
        nodes: nodes ?? this.nodes,
        fallback: fallback ?? this.fallback,
        boundingBox: boundingBox ?? this.boundingBox,
        rotation: rotation ?? this.rotation,
        cornerRadius: cornerRadius,
        opacity: opacity ?? this.opacity,
        fillColorHex: fillColorHex,
        strokeColorHex: strokeColorHex,
        strokeWidth: strokeWidth,
        name: name ?? this.name,
        anchorX: anchorX,
        anchorY: anchorY,
        hyperlink: hyperlink,
        effect: effect,
        fillOverride: fillOverride,
        geometry: geometry,
      );

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'lid': layoutId.name,
        'nodes': [for (final node in nodes) node.toJson()],
        'fb': fallback.name,
        'boundingBox': boundingBox,
        'anchorX': anchorX,
        'anchorY': anchorY,
        'rotation': rotation,
        'cornerRadius': cornerRadius,
        'opacity': opacity,
        'fillColorHex': fillColorHex,
        'strokeColorHex': strokeColorHex,
        'strokeWidth': strokeWidth,
        if (name != null) 'name': name,
        ...v2FieldsToJson(),
      };

  factory SmartArtElement.fromJson(Map<String, dynamic> json) {
    final v2 = Element.readV2Fields(json);
    return SmartArtElement(
      id: json['id'] as String,
      layoutId: SmartArtLayoutId.fromName(json['lid'] as String?),
      nodes: [
        for (final node in (json['nodes'] as List?) ?? const [])
          SmartArtNode.fromJson(Map<String, dynamic>.from(node as Map)),
      ],
      fallback: FallbackStrategy.values.firstWhere(
        (strategy) => strategy.name == json['fb'],
        orElse: () => FallbackStrategy.groupShapes,
      ),
      boundingBox: Element.readBoundingBox(json['boundingBox'], const [50.0, 50.0, 600.0, 400.0]),
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
      cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 0.0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      fillColorHex: json['fillColorHex'] as String? ?? '#2196F3',
      strokeColorHex: json['strokeColorHex'] as String?,
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 0.0,
      name: json['name'] as String?,
      anchorX: (json['anchorX'] as num?)?.toDouble() ?? 0.5,
      anchorY: (json['anchorY'] as num?)?.toDouble() ?? 0.5,
      hyperlink: v2.hyperlink,
      effect: v2.effect,
      fillOverride: v2.fillOverride,
      geometry: v2.geometry,
    );
  }
}
