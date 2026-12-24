import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/painting.dart' show PaintingBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:slide/core/settings/settings_snapshot.dart';
import 'package:slide/core/settings/settings_store.dart';

/// Applies a decoded-image cache ceiling, in bytes.
typedef ImageCacheBudgetApplier = void Function(int maximumSizeBytes);

/// Default applier: pushes the ceiling into Flutter's global image cache.
///
/// `maximumSize` is deliberately left alone. The byte ceiling is the meaningful
/// budget for slide imagery, and capping the entry count as well evicts small
/// thumbnails that cost almost nothing to keep.
///
/// The binding access is guarded rather than asserted because a pure unit test
/// builds the provider with no rendering surface, and reading settings must not
/// require one. A `debugBindingType` check would be wrong here: it compiles out
/// in release, which would silently stop applying the budget in shipped builds.
void applyImageCacheBudget(int maximumSizeBytes) {
  try {
    PaintingBinding.instance.imageCache.maximumSizeBytes = maximumSizeBytes;
  } on FlutterError {
    // No binding: nothing to configure yet.
  }
}

/// Owns the settings snapshot and pushes derived budgets into the framework.
///
/// A [Notifier] rather than a change-notifier singleton so widgets can watch a
/// single field with `select` and skip rebuilds for the rest. Persisting is
/// delegated to [SettingsStore], which debounces, so a slider drag issues one
/// file write instead of one per frame.
class SettingsNotifier extends Notifier<SettingsSnapshot> {
  SettingsNotifier({
    SettingsStore? store,
    ImageCacheBudgetApplier? budgetApplier,
  })  : _store = store ?? SettingsStore(),
        _applyBudget = budgetApplier ?? applyImageCacheBudget;

  final SettingsStore _store;
  final ImageCacheBudgetApplier _applyBudget;

  @override
  SettingsSnapshot build() {
    final snapshot = _store.load();
    // Applied here rather than in a listener so the very first frame already
    // has the user's cache ceiling instead of Flutter's 100 MB default.
    _applyBudget(snapshot.effectiveImageCacheBytes);
    ref.onDispose(_store.dispose);
    return snapshot;
  }

  SettingsStore get store => _store;

  void _update(SettingsSnapshot next) {
    if (next == state) return;
    final cacheChanged =
        next.effectiveImageCacheBytes != state.effectiveImageCacheBytes;
    state = next;
    if (cacheChanged) _applyBudget(next.effectiveImageCacheBytes);
    _store.save(next);
  }

  // General

  void setAutosaveEnabled(bool value) =>
      _update(state.copyWith(autosaveEnabled: value));

  void setAutosaveInterval(int seconds) =>
      _update(state.copyWith(autosaveIntervalSeconds: seconds.clamp(5, 3600)));

  void setDefaultSaveMode(String mode) => _update(
        state.copyWith(defaultSaveMode: mode == 'light' ? 'light' : 'full'),
      );

  // Appearance

  void setAccentColorHex(String hex) =>
      _update(state.copyWith(accentColorHex: hex));

  void setUiDensity(double density) =>
      _update(state.copyWith(uiDensity: density.clamp(0.8, 1.4)));

  void setShowStageShadow(bool value) =>
      _update(state.copyWith(showStageShadow: value));

  // Performance

  void setQualityTier(QualityTier tier) {
    // Switching tier clears the advanced overrides: keeping them would make the
    // tier control appear to do nothing, which reads as a bug.
    _update(state.copyWith(
      qualityTier: tier,
      clearImageCacheOverride: true,
      clearThumbnailOverride: true,
      clearEffectsOverride: true,
    ));
  }

  void setShowFpsHud(bool value) => _update(state.copyWith(showFpsHud: value));

  void setShowMemoryHud(bool value) =>
      _update(state.copyWith(showMemoryHud: value));

  void setUseIsolateForIo(bool value) =>
      _update(state.copyWith(useIsolateForIo: value));

  void setImageCacheMegabytes(int? megabytes) => _update(
        megabytes == null
            ? state.copyWith(clearImageCacheOverride: true)
            : state.copyWith(
                imageCacheMegabytesOverride: megabytes.clamp(16, 2048),
              ),
      );

  void setThumbnailMaxEdge(int? pixels) => _update(
        pixels == null
            ? state.copyWith(clearThumbnailOverride: true)
            : state.copyWith(thumbnailMaxEdgeOverride: pixels.clamp(64, 1024)),
      );

  void setEffectsEnabled(bool? enabled) => _update(
        enabled == null
            ? state.copyWith(clearEffectsOverride: true)
            : state.copyWith(effectsEnabledOverride: enabled),
      );

  // Editing

  void setAutoKeyDefault(bool value) =>
      _update(state.copyWith(autoKeyDefault: value));

  void setSnapToGrid(bool value) => _update(state.copyWith(snapToGrid: value));

  void setGridSize(double size) =>
      _update(state.copyWith(gridSize: size.clamp(1, 128)));

  void setMarqueeSelectsPartial(bool value) =>
      _update(state.copyWith(marqueeSelectsPartial: value));

  void setDefaultFontFamily(String family) =>
      _update(state.copyWith(defaultFontFamily: family));

  // Files

  void setRecentDeckLimit(int limit) =>
      _update(state.copyWith(recentDeckLimit: limit.clamp(1, 100)));

  void setDefaultSaveDirectory(String? path) => _update(
        path == null
            ? state.copyWith(clearDefaultSaveDirectory: true)
            : state.copyWith(defaultSaveDirectory: path),
      );

  void setConfirmLegacyOverwrite(bool value) =>
      _update(state.copyWith(confirmLegacyOverwrite: value));

  // Bulk operations

  void resetSection(SettingsSection section) =>
      _update(state.resetSection(section));

  void resetAll() => _update(const SettingsSnapshot());

  /// Persists immediately, for window close.
  void flush() => _store.flush();
}

/// The settings provider. Widgets watch a slice:
///
/// ```dart
/// final tier = ref.watch(settingsProvider.select((s) => s.qualityTier));
/// ```
final settingsProvider = NotifierProvider<SettingsNotifier, SettingsSnapshot>(
  SettingsNotifier.new,
);
