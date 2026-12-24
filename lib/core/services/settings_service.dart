import 'dart:convert';
import 'dart:io';

import 'package:slide/core/settings/settings_snapshot.dart';
import 'package:slide/core/settings/settings_store.dart';

/// Legacy singleton facade over the v2 settings.
///
/// Deprecated: reads and writes forward to a [SettingsStore] holding a
/// [SettingsSnapshot], so this class and `settingsProvider` observe the same
/// file and cannot disagree. It exists only until T41 converts the last
/// `setState` call sites to `ref.watch(settingsProvider)`.
///
/// New code must not use this. Read the provider instead:
///
/// ```dart
/// final tier = ref.watch(settingsProvider.select((s) => s.qualityTier));
/// ```
@Deprecated('Read settingsProvider instead; removed once T41 lands.')
class SettingsService {
  SettingsService._();

  static final SettingsService instance = SettingsService._();

  final SettingsStore _store = SettingsStore();

  SettingsSnapshot _snapshot = const SettingsSnapshot();
  bool _loaded = false;

  SettingsSnapshot get snapshot {
    load();
    return _snapshot;
  }

  bool get autosaveEnabled => snapshot.autosaveEnabled;

  int get autosaveIntervalSeconds => snapshot.autosaveIntervalSeconds;

  bool get autoKeyDefault => snapshot.autoKeyDefault;

  String get defaultSaveMode => snapshot.defaultSaveMode;

  bool get snapToGrid => snapshot.snapToGrid;

  double get gridSize => snapshot.gridSize;

  QualityTier get qualityTier => snapshot.qualityTier;

  void load() {
    if (_loaded) return;
    _loaded = true;
    _snapshot = _store.load();
  }

  void setAutosave({bool? enabled, int? intervalSeconds}) {
    _mutate(_snapshot.copyWith(
      autosaveEnabled: enabled,
      autosaveIntervalSeconds: intervalSeconds?.clamp(5, 3600),
    ));
  }

  void setAutoKeyDefault(bool value) {
    _mutate(_snapshot.copyWith(autoKeyDefault: value));
  }

  void setDefaultSaveMode(String mode) {
    _mutate(_snapshot.copyWith(
      defaultSaveMode: mode == 'light' ? 'light' : 'full',
    ));
  }

  void _mutate(SettingsSnapshot next) {
    load();
    if (next == _snapshot) return;
    _snapshot = next;
    _store.save(next);
  }

  /// Persists immediately, for window close.
  void flush() => _store.flush();

  /// Test seam: rereads the file so a test that wrote it directly is observed.
  void invalidateForTest() {
    _loaded = false;
    _snapshot = const SettingsSnapshot();
  }

  /// Raw JSON of the current snapshot, used by the About panel's diagnostics.
  String debugDump() =>
      const JsonEncoder.withIndent('  ').convert(snapshot.toJson());

  /// Where the settings live, shown in the Files section.
  String get storePath => _store.file.path;

  /// True when the settings file exists on disk.
  bool get hasStoredSettings => File(storePath).existsSync();
}
