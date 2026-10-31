import 'dart:convert';
import 'dart:io';

/// Persisted app preferences backing the settings page. Same tiny JSON-file
/// convention as the other stores; failures are swallowed because a broken
/// settings file must never keep the app from launching.
class SettingsService {
  SettingsService._();

  static final SettingsService instance = SettingsService._();

  bool autosaveEnabled = true;
  int autosaveIntervalSeconds = 60;

  /// Initial state of the timeline's auto-keyframe magnet.
  bool autoKeyDefault = true;

  /// Save format used by plain Ctrl+S before the user picks one explicitly.
  String defaultSaveMode = 'full';

  File? _file;
  bool _loaded = false;

  File get _storeFile {
    if (_file != null) return _file!;
    final home = Platform.environment['HOME'] ??
        Platform.environment['USERPROFILE'] ??
        Directory.systemTemp.path;
    final dir = Directory('$home/.slide');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return _file = File('${dir.path}/settings.json');
  }

  void load() {
    if (_loaded) return;
    _loaded = true;
    try {
      if (!_storeFile.existsSync()) return;
      final data = jsonDecode(_storeFile.readAsStringSync());
      if (data is! Map<String, dynamic>) return;
      autosaveEnabled = (data['autosaveEnabled'] as bool?) ?? autosaveEnabled;
      autosaveIntervalSeconds =
          (data['autosaveIntervalSeconds'] as num?)?.toInt() ??
              autosaveIntervalSeconds;
      autoKeyDefault = (data['autoKeyDefault'] as bool?) ?? autoKeyDefault;
      defaultSaveMode =
          (data['defaultSaveMode'] as String?) ?? defaultSaveMode;
    } catch (_) {}
  }

  void _persist() {
    try {
      _storeFile.writeAsStringSync(jsonEncode({
        'autosaveEnabled': autosaveEnabled,
        'autosaveIntervalSeconds': autosaveIntervalSeconds,
        'autoKeyDefault': autoKeyDefault,
        'defaultSaveMode': defaultSaveMode,
      }));
    } catch (_) {}
  }

  void setAutosave({bool? enabled, int? intervalSeconds}) {
    load();
    if (enabled != null) autosaveEnabled = enabled;
    if (intervalSeconds != null) autosaveIntervalSeconds = intervalSeconds;
    _persist();
  }

  void setAutoKeyDefault(bool value) {
    load();
    autoKeyDefault = value;
    _persist();
  }

  void setDefaultSaveMode(String mode) {
    load();
    defaultSaveMode = mode;
    _persist();
  }
}
