import 'dart:convert';
import 'dart:io';

/// Remembers recently opened or saved decks so the home screen can list them.
///
/// The store is a small JSON file under the user's home directory; failures
/// are swallowed because a broken recents list must never block the app.
class RecentDecksStore {
  RecentDecksStore._();

  static final RecentDecksStore instance = RecentDecksStore._();

  static const int maxEntries = 8;

  File? _file;
  List<Map<String, dynamic>> _entries = [];

  File get _storeFile {
    if (_file != null) return _file!;
    final home = Platform.environment['HOME'] ??
        Platform.environment['USERPROFILE'] ??
        Directory.systemTemp.path;
    final dir = Directory('$home/.slide');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return _file = File('${dir.path}/recent_decks.json');
  }

  List<Map<String, dynamic>> load() {
    if (_entries.isNotEmpty) return List.of(_entries);
    try {
      if (_storeFile.existsSync()) {
        final decoded = jsonDecode(_storeFile.readAsStringSync());
        if (decoded is List) {
          _entries = decoded.whereType<Map<String, dynamic>>().toList();
        }
      }
    } catch (_) {
      _entries = [];
    }
    return List.of(_entries);
  }

  /// Moves [path] to the front with [title], trimming the list to size.
  void record(String path, String title) {
    final entries = load();
    entries.removeWhere((e) => e['path'] == path);
    entries.insert(0, {'path': path, 'title': title, 'openedAt': DateTime.now().toIso8601String()});
    if (entries.length > maxEntries) {
      entries.removeRange(maxEntries, entries.length);
    }
    _entries = entries;
    _persist();
  }

  void remove(String path) {
    final entries = load();
    entries.removeWhere((e) => e['path'] == path);
    _entries = entries;
    _persist();
  }

  /// Empties the list. Deck files on disk are untouched.
  void clear() {
    load();
    if (_entries.isEmpty) return;
    _entries = [];
    _persist();
  }

  void _persist() {
    try {
      _storeFile.writeAsStringSync(jsonEncode(_entries));
    } catch (_) {}
  }
}
