/// One node in a SmartArt diagram's tree.
class SmartArtNode {
  final String text;
  final List<SmartArtNode> children;

  /// Null means "take the theme accent for this node's position".
  final String? colorHex;

  const SmartArtNode({
    required this.text,
    this.children = const [],
    this.colorHex,
  });

  bool get isLeaf => children.isEmpty;

  /// Nodes in this subtree, including itself.
  int get subtreeSize =>
      1 + children.fold<int>(0, (sum, child) => sum + child.subtreeSize);

  /// Deepest nesting below this node; a leaf is depth 1.
  int get depth => isLeaf
      ? 1
      : 1 +
          children
              .map((child) => child.depth)
              .reduce((a, b) => a > b ? a : b);

  /// Depth-first traversal, parents before children.
  Iterable<SmartArtNode> get flattened sync* {
    yield this;
    for (final child in children) {
      yield* child.flattened;
    }
  }

  SmartArtNode copyWith({
    String? text,
    List<SmartArtNode>? children,
    String? colorHex,
    bool clearColor = false,
  }) =>
      SmartArtNode(
        text: text ?? this.text,
        children: children ?? this.children,
        colorHex: clearColor ? null : (colorHex ?? this.colorHex),
      );

  Map<String, dynamic> toJson() => {
        't': text,
        if (children.isNotEmpty)
          'ch': [for (final child in children) child.toJson()],
        if (colorHex != null) 'c': colorHex,
      };

  factory SmartArtNode.fromJson(Map<String, dynamic> json) => SmartArtNode(
        text: json['t'] as String? ?? '',
        children: [
          for (final child in (json['ch'] as List?) ?? const [])
            SmartArtNode.fromJson(Map<String, dynamic>.from(child as Map)),
        ],
        colorHex: json['c'] as String?,
      );

  @override
  bool operator ==(Object other) {
    if (other is! SmartArtNode) return false;
    if (other.text != text || other.colorHex != colorHex) return false;
    if (other.children.length != children.length) return false;
    for (var index = 0; index < children.length; index++) {
      if (other.children[index] != children[index]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(text, colorHex, children.length);
}
