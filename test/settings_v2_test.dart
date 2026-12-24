import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slide/core/settings/settings_controller.dart';
import 'package:slide/core/settings/settings_snapshot.dart';
import 'package:slide/core/settings/settings_store.dart';

void main() {
  late Directory workspace;
  late File settingsFile;

  /// Byte ceilings the notifier asked for, in order, so the tests assert on the
  /// budget without needing a rendering binding.
  late List<int> appliedBudgets;

  setUp(() {
    workspace = Directory.systemTemp.createTempSync('slide_settings_');
    settingsFile = File('${workspace.path}/settings.json');
    appliedBudgets = [];
  });

  tearDown(() {
    if (workspace.existsSync()) workspace.deleteSync(recursive: true);
  });

  SettingsStore storeForTest() =>
      SettingsStore(file: settingsFile, writeDebounce: Duration.zero);

  ProviderContainer containerForTest(SettingsStore store) {
    final container = ProviderContainer(
      overrides: [
        settingsProvider.overrideWith(
          () => SettingsNotifier(
            store: store,
            budgetApplier: appliedBudgets.add,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  group('QualityTier', () {
    test('budgets increase monotonically with the tier', () {
      expect(
        QualityTier.low.thumbnailMaxEdge,
        lessThan(QualityTier.balanced.thumbnailMaxEdge),
      );
      expect(
        QualityTier.balanced.thumbnailMaxEdge,
        lessThan(QualityTier.high.thumbnailMaxEdge),
      );
      expect(
        QualityTier.low.imageCacheMegabytes,
        lessThan(QualityTier.high.imageCacheMegabytes),
      );
      expect(
        QualityTier.low.maxDecodedPixels,
        lessThan(QualityTier.high.maxDecodedPixels),
      );
      expect(
        QualityTier.low.simplifyThreshold,
        lessThan(QualityTier.high.simplifyThreshold),
      );
    });

    test('low disables effects, high animates thumbnails', () {
      expect(QualityTier.low.effectsEnabled, isFalse);
      expect(QualityTier.balanced.effectsEnabled, isTrue);
      expect(QualityTier.high.animateThumbnails, isTrue);
      expect(QualityTier.balanced.animateThumbnails, isFalse);
    });

    test('an unknown name degrades to balanced', () {
      expect(QualityTier.fromName('ultra'), QualityTier.balanced);
      expect(QualityTier.fromName(null), QualityTier.balanced);
    });
  });

  group('SettingsSnapshot', () {
    test('round-trips every field', () {
      const snapshot = SettingsSnapshot(
        autosaveEnabled: false,
        autosaveIntervalSeconds: 120,
        defaultSaveMode: 'light',
        accentColorHex: '#FF7043',
        uiDensity: 1.2,
        showStageShadow: false,
        qualityTier: QualityTier.high,
        showFpsHud: true,
        showMemoryHud: true,
        useIsolateForIo: false,
        imageCacheMegabytesOverride: 512,
        thumbnailMaxEdgeOverride: 320,
        effectsEnabledOverride: false,
        autoKeyDefault: false,
        snapToGrid: false,
        gridSize: 16,
        marqueeSelectsPartial: true,
        defaultFontFamily: 'Georgia',
        recentDeckLimit: 25,
        defaultSaveDirectory: '/tmp/decks',
        confirmLegacyOverwrite: false,
      );

      final decoded = SettingsSnapshot.fromJson(
        jsonDecode(jsonEncode(snapshot.toJson())) as Map<String, dynamic>,
      );

      expect(decoded, snapshot);
    });

    test('an empty payload yields defaults', () {
      expect(SettingsSnapshot.fromJson(const {}), const SettingsSnapshot());
    });

    test('overrides win over the tier, and clear back to it', () {
      const tiered = SettingsSnapshot(qualityTier: QualityTier.low);
      expect(tiered.effectiveThumbnailMaxEdge, QualityTier.low.thumbnailMaxEdge);
      expect(tiered.effectsEnabled, isFalse);
      expect(tiered.hasPerformanceOverrides, isFalse);

      final overridden = tiered.copyWith(
        thumbnailMaxEdgeOverride: 512,
        effectsEnabledOverride: true,
      );
      expect(overridden.effectiveThumbnailMaxEdge, 512);
      expect(overridden.effectsEnabled, isTrue);
      expect(overridden.hasPerformanceOverrides, isTrue);

      final cleared = overridden.copyWith(
        clearThumbnailOverride: true,
        clearEffectsOverride: true,
      );
      expect(cleared.effectiveThumbnailMaxEdge, QualityTier.low.thumbnailMaxEdge);
      expect(cleared.effectsEnabled, isFalse);
    });

    test('numeric fields are clamped, so a hand-edited zero cannot divide', () {
      final decoded = SettingsSnapshot.fromJson(const {
        'schemaVersion': 2,
        'autosaveIntervalSeconds': 0,
        'gridSize': 0,
        'recentDeckLimit': 0,
        'uiDensity': 99,
        'imageCacheMegabytesOverride': 1,
        'thumbnailMaxEdgeOverride': 4,
      });

      expect(decoded.autosaveIntervalSeconds, 5);
      expect(decoded.gridSize, 1);
      expect(decoded.recentDeckLimit, 1);
      expect(decoded.uiDensity, 1.4);
      expect(decoded.imageCacheMegabytesOverride, 16);
      expect(decoded.thumbnailMaxEdgeOverride, 64);
    });

    test('an unknown save mode degrades to full', () {
      expect(
        SettingsSnapshot.fromJson(const {'defaultSaveMode': 'archive'})
            .defaultSaveMode,
        'full',
      );
    });

    test('a v1 file migrates, preserving its four keys', () {
      final decoded = SettingsSnapshot.fromJson(const {
        'autosaveEnabled': false,
        'autosaveIntervalSeconds': 300,
        'autoKeyDefault': false,
        'defaultSaveMode': 'light',
      });

      expect(decoded.autosaveEnabled, isFalse);
      expect(decoded.autosaveIntervalSeconds, 300);
      expect(decoded.autoKeyDefault, isFalse);
      expect(decoded.defaultSaveMode, 'light');
      // Everything v1 did not carry takes its v2 default.
      expect(decoded.qualityTier, QualityTier.balanced);
      expect(decoded.accentColorHex, '#5B8DEF');
    });

    test('resetSection restores only that section', () {
      const modified = SettingsSnapshot(
        autosaveEnabled: false,
        qualityTier: QualityTier.high,
        gridSize: 32,
        recentDeckLimit: 50,
      );

      final performanceReset =
          modified.resetSection(SettingsSection.performance);
      expect(performanceReset.qualityTier, QualityTier.balanced);
      expect(performanceReset.autosaveEnabled, isFalse);
      expect(performanceReset.gridSize, 32);
      expect(performanceReset.recentDeckLimit, 50);

      final editingReset = modified.resetSection(SettingsSection.editing);
      expect(editingReset.gridSize, 8);
      expect(editingReset.qualityTier, QualityTier.high);
    });

    test('resetting a read-only section is a no-op', () {
      const snapshot = SettingsSnapshot(gridSize: 32);

      expect(snapshot.resetSection(SettingsSection.shortcuts), snapshot);
      expect(snapshot.resetSection(SettingsSection.about), snapshot);
      expect(SettingsSection.shortcuts.isReadOnly, isTrue);
      expect(SettingsSection.performance.isReadOnly, isFalse);
    });

    test('cache budget is reported in bytes for the framework', () {
      const snapshot = SettingsSnapshot(imageCacheMegabytesOverride: 64);

      expect(snapshot.effectiveImageCacheBytes, 64 * 1024 * 1024);
    });
  });

  group('SettingsStore', () {
    test('load returns defaults when no file exists', () {
      expect(storeForTest().load(), const SettingsSnapshot());
    });

    test('save then load round-trips', () {
      final store = storeForTest();
      const snapshot = SettingsSnapshot(
        qualityTier: QualityTier.high,
        gridSize: 24,
      );

      store.save(snapshot);
      store.flush();

      expect(settingsFile.existsSync(), isTrue);
      expect(storeForTest().load(), snapshot);
    });

    test('corrupt json yields defaults instead of throwing', () {
      settingsFile.writeAsStringSync('{"qualityTier": ');

      expect(storeForTest().load(), const SettingsSnapshot());
    });

    test('a json array yields defaults', () {
      settingsFile.writeAsStringSync('[1, 2, 3]');

      expect(storeForTest().load(), const SettingsSnapshot());
    });

    test('the write is atomic: no .tmp file is left behind', () {
      final store = storeForTest();
      store.save(const SettingsSnapshot(gridSize: 16));
      store.flush();

      expect(File('${settingsFile.path}.tmp').existsSync(), isFalse);
      expect(settingsFile.existsSync(), isTrue);
    });

    test('writes coalesce: only the last queued snapshot lands', () async {
      final store = SettingsStore(
        file: settingsFile,
        writeDebounce: const Duration(milliseconds: 40),
      );

      for (var size = 1.0; size <= 20; size++) {
        store.save(SettingsSnapshot(gridSize: size));
      }
      // Nothing written yet: every save replaced the pending timer.
      expect(settingsFile.existsSync(), isFalse);

      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(settingsFile.existsSync(), isTrue);
      expect(storeForTest().load().gridSize, 20);
    });

    test('saving an unchanged snapshot does not rewrite the file', () {
      final store = storeForTest();
      const snapshot = SettingsSnapshot(gridSize: 12);
      store.save(snapshot);
      store.flush();
      final firstModified = settingsFile.lastModifiedSync();

      store.save(snapshot);
      store.flush();

      expect(settingsFile.lastModifiedSync(), firstModified);
    });

    test('deleteFile drops the file and cancels a pending write', () {
      final store = SettingsStore(
        file: settingsFile,
        writeDebounce: const Duration(seconds: 5),
      );
      store.save(const SettingsSnapshot(gridSize: 16));
      store.deleteFile();
      store.flush();

      expect(settingsFile.existsSync(), isFalse);
    });
  });

  group('SettingsNotifier', () {
    test('build loads the persisted snapshot', () {
      settingsFile.writeAsStringSync(
        jsonEncode(const SettingsSnapshot(gridSize: 32).toJson()),
      );

      final container = containerForTest(storeForTest());

      expect(container.read(settingsProvider).gridSize, 32);
    });

    test('build applies the image cache budget on the first read', () {
      settingsFile.writeAsStringSync(
        jsonEncode(
          const SettingsSnapshot(imageCacheMegabytesOverride: 64).toJson(),
        ),
      );

      final container = containerForTest(storeForTest());
      container.read(settingsProvider);

      expect(appliedBudgets, [64 * 1024 * 1024]);
    });

    test('changing the tier updates the cache budget', () {
      final container = containerForTest(storeForTest());
      final notifier = container.read(settingsProvider.notifier);

      notifier.setQualityTier(QualityTier.low);

      expect(
        appliedBudgets.last,
        QualityTier.low.imageCacheMegabytes * 1024 * 1024,
      );
    });

    test('a change that does not move the budget does not reapply it', () {
      final container = containerForTest(storeForTest());
      final notifier = container.read(settingsProvider.notifier);
      final budgetsAfterBuild = appliedBudgets.length;

      notifier.setGridSize(16);

      expect(appliedBudgets, hasLength(budgetsAfterBuild));
    });

    test('changing the tier clears advanced overrides', () {
      final container = containerForTest(storeForTest());
      final notifier = container.read(settingsProvider.notifier);

      notifier.setThumbnailMaxEdge(512);
      notifier.setEffectsEnabled(false);
      expect(container.read(settingsProvider).hasPerformanceOverrides, isTrue);

      notifier.setQualityTier(QualityTier.high);

      expect(container.read(settingsProvider).hasPerformanceOverrides, isFalse);
      expect(
        container.read(settingsProvider).effectiveThumbnailMaxEdge,
        QualityTier.high.thumbnailMaxEdge,
      );
    });

    test('setters clamp out-of-range input', () {
      final container = containerForTest(storeForTest());
      final notifier = container.read(settingsProvider.notifier);

      notifier.setAutosaveInterval(0);
      notifier.setGridSize(0);
      notifier.setRecentDeckLimit(9999);
      notifier.setUiDensity(5);

      final snapshot = container.read(settingsProvider);
      expect(snapshot.autosaveIntervalSeconds, 5);
      expect(snapshot.gridSize, 1);
      expect(snapshot.recentDeckLimit, 100);
      expect(snapshot.uiDensity, 1.4);
    });

    test('changes persist across a simulated restart', () {
      final store = storeForTest();
      final container = containerForTest(store);
      container.read(settingsProvider.notifier)
        ..setQualityTier(QualityTier.high)
        ..setGridSize(24)
        ..setAutosaveEnabled(false)
        ..setDefaultFontFamily('Georgia');
      store.flush();

      final restarted = containerForTest(storeForTest());
      final reloaded = restarted.read(settingsProvider);

      expect(reloaded.qualityTier, QualityTier.high);
      expect(reloaded.gridSize, 24);
      expect(reloaded.autosaveEnabled, isFalse);
      expect(reloaded.defaultFontFamily, 'Georgia');
    });

    test('resetSection leaves other sections alone', () {
      final container = containerForTest(storeForTest());
      final notifier = container.read(settingsProvider.notifier);
      notifier
        ..setGridSize(32)
        ..setQualityTier(QualityTier.high);

      notifier.resetSection(SettingsSection.editing);

      expect(container.read(settingsProvider).gridSize, 8);
      expect(container.read(settingsProvider).qualityTier, QualityTier.high);
    });

    test('resetAll restores every default', () {
      final container = containerForTest(storeForTest());
      final notifier = container.read(settingsProvider.notifier);
      notifier
        ..setGridSize(32)
        ..setQualityTier(QualityTier.high)
        ..setShowFpsHud(true);

      notifier.resetAll();

      expect(container.read(settingsProvider), const SettingsSnapshot());
    });

    test('a corrupt file still boots the provider with defaults', () {
      settingsFile.writeAsStringSync('not json at all');

      final container = containerForTest(storeForTest());

      expect(container.read(settingsProvider), const SettingsSnapshot());
    });

    test('watching a slice does not rebuild for unrelated changes', () {
      final container = containerForTest(storeForTest());
      var gridRebuilds = 0;

      container.listen(
        settingsProvider.select((snapshot) => snapshot.gridSize),
        (previous, next) => gridRebuilds++,
        fireImmediately: false,
      );

      container.read(settingsProvider.notifier).setShowFpsHud(true);
      expect(gridRebuilds, 0);

      container.read(settingsProvider.notifier).setGridSize(16);
      expect(gridRebuilds, 1);
    });
  });
}
