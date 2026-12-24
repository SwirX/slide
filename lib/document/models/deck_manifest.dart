import 'package:slide/document/models/deck_asset.dart';

enum DeckSaveMode { full, light }

/// Raised when a bundle declares a format this build cannot read.
class DeckFormatVersionException implements Exception {
  final String foundVersion;
  final String supportedVersion;

  const DeckFormatVersionException({
    required this.foundVersion,
    required this.supportedVersion,
  });

  @override
  String toString() =>
      'This deck was saved by a newer version of Slide '
      '($foundVersion; this build reads up to $supportedVersion).';
}

class DeckManifest {
  static const String currentFormatVersion = 'sldeck-2';
  static const String legacyFormatVersion = 'sldeck-1';

  /// Versions this build can read, oldest first.
  static const List<String> readableVersions = [
    legacyFormatVersion,
    currentFormatVersion,
  ];

  final String formatVersion;
  final DeckSaveMode saveMode;
  final DateTime savedAt;
  final Map<String, dynamic> presentationJson;
  final List<DeckAsset> assets;

  /// Set when a `sldeck-1` bundle was upgraded in memory, so the save path can
  /// warn before overwriting the older file.
  final String? migratedFrom;

  const DeckManifest({
    this.formatVersion = currentFormatVersion,
    required this.saveMode,
    required this.savedAt,
    required this.presentationJson,
    this.assets = const [],
    this.migratedFrom,
  });

  bool get wasMigrated => migratedFrom != null;

  bool get isLegacyFormat => formatVersion == legacyFormatVersion;

  Map<String, dynamic> toJson() => {
        'formatVersion': formatVersion,
        'saveMode': saveMode.name,
        'savedAt': savedAt.toIso8601String(),
        'presentation': presentationJson,
        'assets': assets.map((asset) => asset.toJson()).toList(),
        if (migratedFrom != null) 'migratedFrom': migratedFrom,
      };

  /// Reads a manifest, rejecting a future format rather than silently dropping
  /// the fields it does not understand.
  factory DeckManifest.fromJson(Map<String, dynamic> json) {
    final declared = json['formatVersion'] as String? ?? legacyFormatVersion;
    if (!readableVersions.contains(declared)) {
      throw DeckFormatVersionException(
        foundVersion: declared,
        supportedVersion: currentFormatVersion,
      );
    }
    return DeckManifest(
      formatVersion: declared,
      saveMode:
          json['saveMode'] == 'light' ? DeckSaveMode.light : DeckSaveMode.full,
      savedAt: DateTime.tryParse(json['savedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      presentationJson: Map<String, dynamic>.from(json['presentation'] as Map),
      assets: ((json['assets'] as List?) ?? [])
          .map((asset) => DeckAsset.fromJson(Map<String, dynamic>.from(asset)))
          .toList(),
      migratedFrom: json['migratedFrom'] as String?,
    );
  }

  DeckManifest copyWith({
    String? formatVersion,
    DeckSaveMode? saveMode,
    DateTime? savedAt,
    Map<String, dynamic>? presentationJson,
    List<DeckAsset>? assets,
    String? migratedFrom,
  }) =>
      DeckManifest(
        formatVersion: formatVersion ?? this.formatVersion,
        saveMode: saveMode ?? this.saveMode,
        savedAt: savedAt ?? this.savedAt,
        presentationJson: presentationJson ?? this.presentationJson,
        assets: assets ?? this.assets,
        migratedFrom: migratedFrom ?? this.migratedFrom,
      );
}
