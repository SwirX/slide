import 'dart:convert';
import 'dart:io';

/// Persisted font choices: recently used families, starred favorites, and
/// the default family applied to newly created text elements.
class FontPreferencesService {
  FontPreferencesService._();

  static final FontPreferencesService instance = FontPreferencesService._();

  static const int maxRecents = 6;

  final List<String> recents = [];
  final Set<String> favorites = {};
  String defaultFamily = 'Inter';

  File? _file;
  bool _loaded = false;

  File get _storeFile {
    if (_file != null) return _file!;
    final home =
        Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ??
            Directory.systemTemp.path;
    final dir = Directory('$home/.slide');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return _file = File('${dir.path}/font_preferences.json');
  }

  void load() {
    if (_loaded) return;
    _loaded = true;
    try {
      if (!_storeFile.existsSync()) return;
      final data = jsonDecode(_storeFile.readAsStringSync());
      if (data is Map<String, dynamic>) {
        recents
          ..clear()
          ..addAll((data['recents'] as List<dynamic>? ?? [])
              .whereType<String>());
        favorites
          ..clear()
          ..addAll((data['favorites'] as List<dynamic>? ?? [])
              .whereType<String>());
        defaultFamily = (data['defaultFamily'] ?? 'Inter') as String;
      }
    } catch (_) {}
  }

  void _persist() {
    try {
      _storeFile.writeAsStringSync(jsonEncode({
        'recents': recents,
        'favorites': favorites.toList(),
        'defaultFamily': defaultFamily,
      }));
    } catch (_) {}
  }

  /// Moves a family to the top of the recents list.
  void recordUse(String family) {
    load();
    recents.remove(family);
    recents.insert(0, family);
    if (recents.length > maxRecents) {
      recents.removeRange(maxRecents, recents.length);
    }
    _persist();
  }

  /// Stars or unstars a family; returns the new favorite state.
  bool toggleFavorite(String family) {
    load();
    if (!favorites.add(family)) {
      favorites.remove(family);
    }
    _persist();
    return favorites.contains(family);
  }

  bool isFavorite(String family) {
    load();
    return favorites.contains(family);
  }

  void setDefault(String family) {
    load();
    defaultFamily = family;
    _persist();
  }
}
