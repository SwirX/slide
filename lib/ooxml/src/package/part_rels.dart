import 'package:slide/ooxml/src/package/xml_lookup.dart';
import 'package:xml/xml.dart';

/// One relationship within a part's `.rels` file.
class Relationship {
  const Relationship({
    required this.id,
    required this.type,
    required this.target,
    required this.external,
  });

  final String id;
  final String type;
  final String target;

  /// External relationships (e.g. hyperlinks) point outside the package; their
  /// [target] must not be resolved as a package part.
  final bool external;
}

/// Parsed `_rels/<part>.rels`, resolving relationship ids to target parts.
///
/// The owning part's directory is retained so a relative target like
/// `../media/image1.png` can be resolved to an absolute part name, which is the
/// step that makes a relationship target usable with `PptxPackage.readPart`.
class PartRels {
  const PartRels._(this._byId, this._ownerDirectory);

  final Map<String, Relationship> _byId;

  /// Directory of the owning part, slash-rooted, e.g. `/ppt/slides`.
  final String _ownerDirectory;

  static PartRels parse(String xml, {required String ownerPartName}) {
    final XmlDocument document;
    try {
      document = XmlDocument.parse(xml);
    } on XmlException catch (error) {
      throw PptxFormatException(
        'relationships are not valid XML: ${error.message}',
        partName: ownerPartName,
      );
    }

    final byId = <String, Relationship>{};
    for (final element in document.rootElement.childrenNamed('Relationship')) {
      final id = element.attr('Id');
      final type = element.attr('Type');
      final target = element.attr('Target');
      if (id == null || type == null || target == null) continue;

      final mode = element.attr('TargetMode')?.toLowerCase();
      byId[id] = Relationship(
        id: id,
        type: type,
        target: target,
        external: mode == 'external',
      );
    }

    return PartRels._(byId, _directoryOf(ownerPartName));
  }

  /// An empty rels set, for a part that declares none.
  factory PartRels.empty(String ownerPartName) =>
      PartRels._(const {}, _directoryOf(ownerPartName));

  Relationship? byId(String relationshipId) => _byId[relationshipId];

  String? targetOf(String relationshipId) => _byId[relationshipId]?.target;

  String? typeOf(String relationshipId) => _byId[relationshipId]?.type;

  bool isExternal(String relationshipId) =>
      _byId[relationshipId]?.external ?? false;

  /// [targetOf] resolved to an absolute part name, or null for an external or
  /// unknown relationship. External targets are left to the caller because
  /// they are URLs, not parts.
  String? absoluteTargetOf(String relationshipId) {
    final relationship = _byId[relationshipId];
    if (relationship == null || relationship.external) return null;
    return _resolve(relationship.target);
  }

  /// Relationship ids of a given [relationshipType], in declaration order.
  List<String> idsWithType(String relationshipType) => [
        for (final entry in _byId.entries)
          if (entry.value.type == relationshipType) entry.key,
      ];

  /// Absolute part names for every internal relationship of [relationshipType].
  List<String> targetsWithType(String relationshipType) => [
        for (final entry in _byId.entries)
          if (entry.value.type == relationshipType && !entry.value.external)
            _resolve(entry.value.target),
      ];

  /// Resolves a possibly-relative target against the owner's directory,
  /// collapsing `..` segments into an absolute, slash-rooted part name.
  String _resolve(String target) {
    if (target.startsWith('/')) return target;

    final segments = <String>[
      ..._ownerDirectory.split('/').where((s) => s.isNotEmpty),
    ];
    for (final segment in target.split('/')) {
      if (segment.isEmpty || segment == '.') continue;
      if (segment == '..') {
        if (segments.isNotEmpty) segments.removeLast();
      } else {
        segments.add(segment);
      }
    }
    return '/${segments.join('/')}';
  }

  /// The `_rels/<name>.rels` part name for [partName].
  ///
  /// A part's relationships live in a `_rels` folder beside it, named after the
  /// part with a `.rels` suffix. The package root's rels is `/_rels/.rels`.
  static String relsPartFor(String partName) {
    final normalized = partName.startsWith('/') ? partName : '/$partName';
    final slash = normalized.lastIndexOf('/');
    final directory = normalized.substring(0, slash);
    final file = normalized.substring(slash + 1);
    return '$directory/_rels/$file.rels';
  }

  static String _directoryOf(String partName) {
    final normalized = partName.startsWith('/') ? partName : '/$partName';
    final slash = normalized.lastIndexOf('/');
    return slash <= 0 ? '/' : normalized.substring(0, slash);
  }
}
