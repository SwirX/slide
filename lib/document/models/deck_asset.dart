enum DeckAssetKind { image, font, thumbnail, media }

/// A binary resource embedded in a .sldeck archive.
///
/// [originPath] is the absolute path the element referenced at save time so
/// the loader can remap it when the original file is missing on another
/// machine.
class DeckAsset {
  final String id;
  final DeckAssetKind kind;
  final String fileName;
  final String originPath;

  const DeckAsset({
    required this.id,
    required this.kind,
    required this.fileName,
    required this.originPath,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'fileName': fileName,
        'originPath': originPath,
      };

  factory DeckAsset.fromJson(Map<String, dynamic> json) => DeckAsset(
        id: json['id'] as String,
        kind: DeckAssetKind.values.firstWhere(
          (kind) => kind.name == json['kind'],
          orElse: () => DeckAssetKind.image,
        ),
        fileName: json['fileName'] as String,
        originPath: json['originPath'] as String,
      );
}
