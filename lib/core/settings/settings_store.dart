import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:slide/core/settings/settings_snapshot.dart';

/// Reads and writes `~/.slide/settings.json`.
///
/// Three properties the previous singleton did not have:
///
/// 1. Writes are debounced. Dragging a slider used to issue one synchronous
///    file write per frame; now the last value within [writeDebounce] wins.
/// 2. Writes are atomic. A temp file is renamed into place, so a crash cannot
///    leave a half-written settings file that reads as corrupt next launch.
/// 3. Reads never throw. A corrupt or unreadable file yields defaults, because
///    settings must not be able to stop the app from launching.
class SettingsStore {
  SettingsStore({File? file, this.writeDebounce = const Duration(milliseconds: 250)})
      : _explicitFile = file;

  /// Coalescing window for persistence. Long enough to absorb a slider drag,
  /// short enough that closing the window right after a change still saves.
  final Duration writeDebounce;

  final File? _explicitFile;

  File? _resolvedFile;
  Timer? _pendingWrite;
  SettingsSnapshot? _pendingSnapshot;
  SettingsSnapshot? _lastPersisted;

  File get file {
    if (_explicitFile != null) return _explicitFile;
    if (_resolvedFile != null) return _resolvedFile!;

    final home = Platform.environment['HOME'] ??
        Platform.environment['USERPROFILE'] ??
        Directory.systemTemp.path;
    final directory = Directory('$home${Platform.pathSeparator}.slide');
    if (!directory.existsSync()) {
      directory.createSync(recursive: true);
    }
    return _resolvedFile =
        File('${directory.path}${Platform.pathSeparator}settings.json');
  }

  /// Loads the snapshot, falling back to defaults on any failure.
  ///
  /// Synchronous because it runs once during startup, before the first frame,
  /// and an async hop there would show a flash of default-styled UI.
  SettingsSnapshot load() {
    try {
      if (!file.existsSync()) return const SettingsSnapshot();
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map<String, dynamic>) {
        return const SettingsSnapshot();
      }
      final snapshot = SettingsSnapshot.fromJson(decoded);
      _lastPersisted = snapshot;
      return snapshot;
    } on FormatException catch (error) {
      assert(() {
        debugPrint('SettingsStore: settings.json is not valid JSON: $error');
        return true;
      }());
      return const SettingsSnapshot();
    } on FileSystemException catch (error) {
      assert(() {
        debugPrint('SettingsStore: could not read settings: ${error.message}');
        return true;
      }());
      return const SettingsSnapshot();
    }
  }

  /// Queues [snapshot] for persistence, replacing any pending write.
  ///
  /// Returns immediately. A snapshot equal to the last persisted one is
  /// discarded, so a no-op UI interaction costs nothing.
  void save(SettingsSnapshot snapshot) {
    if (_lastPersisted != null && snapshot == _lastPersisted) return;

    _pendingSnapshot = snapshot;
    _pendingWrite?.cancel();
    _pendingWrite = Timer(writeDebounce, _flushPending);
  }

  /// Writes any queued snapshot immediately.
  ///
  /// Called on window close and by tests, so a change made moments before exit
  /// is not lost to the debounce.
  void flush() {
    _pendingWrite?.cancel();
    _pendingWrite = null;
    _flushPending();
  }

  void _flushPending() {
    final snapshot = _pendingSnapshot;
    _pendingSnapshot = null;
    _pendingWrite = null;
    if (snapshot == null) return;

    try {
      final target = file;
      final temp = File('${target.path}.tmp');
      temp.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(snapshot.toJson()),
        flush: true,
      );
      temp.renameSync(target.path);
      _lastPersisted = snapshot;
    } on FileSystemException catch (error) {
      // A read-only home directory must not crash the app mid-edit.
      assert(() {
        debugPrint('SettingsStore: could not write settings: ${error.message}');
        return true;
      }());
    }
  }

  /// Deletes the settings file, so the next [load] returns defaults.
  void deleteFile() {
    _pendingWrite?.cancel();
    _pendingWrite = null;
    _pendingSnapshot = null;
    _lastPersisted = null;
    try {
      if (file.existsSync()) file.deleteSync();
    } on FileSystemException {
      // Nothing actionable; the caller already has defaults in memory.
    }
  }

  void dispose() {
    flush();
  }
}
