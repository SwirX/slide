import 'package:slide/document/models/deck_asset.dart';

enum DeckSaveMode { full, light }

class DeckManifest {
  static const String currentFormatVersion = 'sldeck-1';

  final String formatVersion;
  final DeckSaveMode saveMode;
  final DateTime savedAt;
  final Map<String, dynamic> presentationJson;
  final List<DeckAsset> assets;

  const DeckManifest({
    this.formatVersion = currentFormatVersion,
    required this.saveMode,
    required this.savedAt,
    required this.presentationJson,
    this.assets = const [],
  });

  Map<String, dynamic> toJson() => {
        'formatVersion': formatVersion,
        'saveMode': saveMode.name,
        'savedAt': savedAt.toIso8601String(),
        'presentation': presentationJson,
        'assets': assets.map((asset) => asset.toJson()).toList(),
      };

  factory DeckManifest.fromJson(Map<String, dynamic> json) => DeckManifest(
        formatVersion: json['formatVersion'] as String? ?? currentFormatVersion,
        saveMode: json['saveMode'] == 'light'
            ? DeckSaveMode.light
            : DeckSaveMode.full,
        savedAt: DateTime.tryParse(json['savedAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        presentationJson:
            Map<String, dynamic>.from(json['presentation'] as Map),
        assets: ((json['assets'] as List?) ?? [])
            .map((asset) => DeckAsset.fromJson(Map<String, dynamic>.from(asset)))
            .toList(),
      );
}
