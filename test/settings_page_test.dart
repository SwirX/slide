import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slide/core/branding/app_identity.dart';
import 'package:slide/core/settings/settings_controller.dart';
import 'package:slide/core/settings/settings_snapshot.dart';
import 'package:slide/core/settings/settings_store.dart';
import 'package:slide/ui/pages/settings/settings_catalog.dart';
import 'package:slide/ui/pages/settings_page.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/theme/design_v2.dart';

void main() {
  late Directory workspace;
  late File settingsFile;

  setUp(() {
    workspace = Directory.systemTemp.createTempSync('slide_settings_ui_');
    settingsFile = File('${workspace.path}/settings.json');
  });

  tearDown(() {
    if (workspace.existsSync()) workspace.deleteSync(recursive: true);
  });

  SettingsStore storeForTest() =>
      SettingsStore(file: settingsFile, writeDebounce: Duration.zero);

  Future<SettingsStore> pumpSettings(WidgetTester tester) async {
    final store = storeForTest();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(
            () => SettingsNotifier(store: store, budgetApplier: (_) {}),
          ),
        ],
        child: const MaterialApp(home: SettingsPage()),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  group('SettingsCatalog', () {
    test('every entry belongs to an editable section', () {
      for (final entry in SettingsCatalog.entries) {
        expect(
          entry.section.isReadOnly,
          isFalse,
          reason: '${entry.id} is indexed but its section stores nothing',
        );
      }
    });

    test('entry ids are unique', () {
      final ids = SettingsCatalog.entries.map((entry) => entry.id).toList();

      expect(ids.toSet(), hasLength(ids.length));
    });

    test('every editable section has at least one indexed entry', () {
      for (final section in SettingsSection.values) {
        if (section.isReadOnly) continue;
        expect(
          SettingsCatalog.countFor(section),
          greaterThan(0),
          reason: '${section.label} has no searchable settings',
        );
      }
    });

    test('an empty query means no filter', () {
      expect(SettingsCatalog.matchingIds(''), isNull);
      expect(SettingsCatalog.matchingIds('   '), isNull);
    });

    test('matching finds a setting by its label', () {
      final matches = SettingsCatalog.matchingIds('autosave');

      expect(matches, contains('autosave'));
      expect(matches, contains('autosaveInterval'));
    });

    test('matching finds a setting by keyword, not just label', () {
      // "memory" does not appear in the thumbnail label but is the concept a
      // user searches for.
      expect(SettingsCatalog.matchingIds('ram'), contains('imageCache'));
      expect(SettingsCatalog.matchingIds('lag'), contains('qualityTier'));
      expect(SettingsCatalog.matchingIds('freeze'), contains('isolateIo'));
    });

    test('matching is case insensitive', () {
      expect(
        SettingsCatalog.matchingIds('QUALITY'),
        SettingsCatalog.matchingIds('quality'),
      );
    });

    test('a query with no hits yields an empty set, not null', () {
      final matches = SettingsCatalog.matchingIds('zzzznotasetting');

      expect(matches, isNotNull);
      expect(matches, isEmpty);
    });

    test('matchingSections reports only sections with hits', () {
      final sections = SettingsCatalog.matchingSections('thumbnail');

      expect(sections, contains(SettingsSection.performance));
      expect(sections, isNot(contains(SettingsSection.general)));
    });

    test('every section has an icon and a description', () {
      for (final section in SettingsSection.values) {
        expect(SettingsCatalog.iconFor(section), isA<IconData>());
        expect(SettingsCatalog.descriptionFor(section), isNotEmpty);
      }
    });
  });

  group('design tokens', () {
    test('focus ring is bright enough to see against both surfaces', () {
      // WCAG 2.2 asks for 3:1 on a non-text focus indicator. Computed here
      // rather than eyeballed so a future palette change cannot quietly break
      // keyboard visibility.
      double relativeLuminance(Color color) {
        double channel(double value) {
          final srgb = value;
          return srgb <= 0.03928
              ? srgb / 12.92
              : _pow((srgb + 0.055) / 1.055, 2.4);
        }

        return 0.2126 * channel(color.r) +
            0.7152 * channel(color.g) +
            0.0722 * channel(color.b);
      }

      double contrast(Color a, Color b) {
        final la = relativeLuminance(a);
        final lb = relativeLuminance(b);
        final lighter = la > lb ? la : lb;
        final darker = la > lb ? lb : la;
        return (lighter + 0.05) / (darker + 0.05);
      }

      expect(contrast(Ds2.focusRing, Ds.panel), greaterThanOrEqualTo(3.0));
      expect(contrast(Ds2.focusRing, Ds.raised), greaterThanOrEqualTo(3.0));
      expect(contrast(Ds2.focusRing, Ds2.sunken), greaterThanOrEqualTo(3.0));
    });

    test('row height clears the minimum pointer target', () {
      expect(Ds2.rowHeight, greaterThanOrEqualTo(24));
    });

    test('prose measure stays inside a readable line length', () {
      // Roughly 75 characters at 12.5px Inter.
      expect(Ds2.proseMaxWidth, lessThanOrEqualTo(640));
    });

    test('distinct colours do not repeat for neighbouring indices', () {
      final colours = [for (var i = 0; i < 12; i++) distinctColorForIndex(i)];

      expect(colours.toSet(), hasLength(colours.length));
      for (var i = 1; i < colours.length; i++) {
        expect(
          colours[i],
          isNot(colours[i - 1]),
          reason: 'series $i and ${i - 1} would be indistinguishable',
        );
      }
    });

    test('byte formatting picks the smallest readable unit', () {
      expect(formatByteSize(512), '512 B');
      expect(formatByteSize(2048), '2.0 KB');
      expect(formatByteSize(15 * 1024 * 1024), '15 MB');
      expect(formatByteSize(3 * 1024 * 1024 * 1024), '3.0 GB');
    });
  });

  group('SettingsPage', () {
    testWidgets('renders the rail with every section', (tester) async {
      await pumpSettings(tester);

      for (final section in SettingsSection.values) {
        expect(
          find.text(section.label),
          findsWidgets,
          reason: '${section.label} missing from the rail',
        );
      }
    });

    testWidgets('opens on General', (tester) async {
      await pumpSettings(tester);

      expect(find.text('Saving'), findsOneWidget);
      expect(find.text('Quality'), findsNothing);
    });

    testWidgets('selecting a rail item swaps the detail pane', (tester) async {
      await pumpSettings(tester);

      await tester.tap(find.text('Performance').first);
      await tester.pumpAndSettle();

      expect(find.text('Budgets'), findsOneWidget);
      expect(find.text('Diagnostics'), findsOneWidget);
      expect(find.text('Saving'), findsNothing);
    });

    testWidgets('toggling quality persists and survives a restart',
        (tester) async {
      final store = await pumpSettings(tester);

      await tester.tap(find.text('Performance').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('High'));
      await tester.pumpAndSettle();
      store.flush();

      expect(storeForTest().load().qualityTier, QualityTier.high);
    });

    testWidgets('search filters rows across sections', (tester) async {
      await pumpSettings(tester);

      await tester.enterText(find.byType(TextField).first, 'thumbnail');
      await tester.pumpAndSettle();

      // The query lives in Performance, so the pane jumps there.
      expect(find.text('Thumbnail resolution'), findsOneWidget);
      expect(find.text('Autosave'), findsNothing);
    });

    testWidgets('a query with no hits shows the empty state', (tester) async {
      await pumpSettings(tester);

      await tester.enterText(find.byType(TextField).first, 'zzzznotasetting');
      await tester.pumpAndSettle();

      expect(find.textContaining('Nothing matches'), findsOneWidget);
    });

    testWidgets('clearing the search restores every row in the open section',
        (tester) async {
      await pumpSettings(tester);

      await tester.enterText(find.byType(TextField).first, 'thumbnail');
      await tester.pumpAndSettle();
      // The pane jumped to Performance, where the only hit lives.
      expect(find.text('Thumbnail resolution'), findsOneWidget);
      expect(find.text('Quality'), findsWidgets);

      await tester.enterText(find.byType(TextField).first, '');
      await tester.pumpAndSettle();

      // Clearing must not yank the user back to General; it restores the rows
      // hidden by the filter in the section they are looking at.
      expect(find.text('Budgets'), findsOneWidget);
      expect(find.text('Diagnostics'), findsOneWidget);
      expect(find.text('Frame rate overlay'), findsOneWidget);
    });

    testWidgets('the footer reports the match count while searching',
        (tester) async {
      await pumpSettings(tester);

      expect(
        find.text('${SettingsCatalog.entries.length} settings'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField).first, 'thumbnail');
      await tester.pumpAndSettle();

      final matches = SettingsCatalog.matchingIds('thumbnail')!.length;
      expect(
        find.text('$matches ${matches == 1 ? 'match' : 'matches'}'),
        findsOneWidget,
      );
    });

    testWidgets('per-section reset restores only that section', (tester) async {
      final store = await pumpSettings(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsPage)),
      );

      container.read(settingsProvider.notifier)
        ..setGridSize(32)
        ..setQualityTier(QualityTier.high);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Editing').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Reset editing to defaults'));
      await tester.pumpAndSettle();
      store.flush();

      final reloaded = storeForTest().load();
      expect(reloaded.gridSize, 8);
      expect(reloaded.qualityTier, QualityTier.high);
    });

    testWidgets('a dependent row hides when its parent toggle is off',
        (tester) async {
      await pumpSettings(tester);

      expect(find.text('Autosave interval'), findsOneWidget);

      await tester.tap(find.byType(DsSwitch).first);
      await tester.pumpAndSettle();

      expect(find.text('Autosave interval'), findsNothing);
    });

    testWidgets('the shortcuts section renders keycaps, not raw text',
        (tester) async {
      await pumpSettings(tester);

      await tester.tap(find.text('Shortcuts').first);
      await tester.pumpAndSettle();

      expect(find.byType(Keycaps), findsWidgets);
      expect(find.text('Tools'), findsOneWidget);
    });

    testWidgets('the about section shows the version from AppIdentity',
        (tester) async {
      await pumpSettings(tester);

      await tester.tap(find.text('About').first);
      await tester.pumpAndSettle();

      expect(find.text('Version ${AppIdentity.version}'), findsOneWidget);
    });

    testWidgets('the danger zone appears only when Files is unfiltered',
        (tester) async {
      await pumpSettings(tester);

      await tester.tap(find.text('Files').first);
      await tester.pumpAndSettle();
      expect(find.text('Irreversible actions'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'recent');
      await tester.pumpAndSettle();
      expect(find.text('Irreversible actions'), findsNothing);
    });

    testWidgets('a destructive action asks before running', (tester) async {
      final store = await pumpSettings(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsPage)),
      );
      container.read(settingsProvider.notifier).setGridSize(32);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Files').first);
      await tester.pumpAndSettle();
      // The danger zone sits below the fold at the test window size.
      await tester.scrollUntilVisible(
        find.widgetWithText(FlatActionButton, 'Run').last,
        160,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FlatActionButton, 'Run').last);
      await tester.pumpAndSettle();

      expect(find.text('Reset every setting?'), findsOneWidget);

      // Cancelling must leave the value alone.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      store.flush();
      expect(storeForTest().load().gridSize, 32);
    });

    testWidgets('confirming a destructive action applies it', (tester) async {
      final store = await pumpSettings(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsPage)),
      );
      container.read(settingsProvider.notifier).setGridSize(32);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Files').first);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.widgetWithText(FlatActionButton, 'Run').last,
        160,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FlatActionButton, 'Run').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(PrimaryButton, 'Reset'));
      await tester.pumpAndSettle();
      store.flush();

      expect(storeForTest().load().gridSize, 8);
    });

    testWidgets('a corrupt settings file still renders the page',
        (tester) async {
      settingsFile.writeAsStringSync('{{{not json');

      await pumpSettings(tester);

      expect(find.text('Saving'), findsOneWidget);
    });

    testWidgets('no row overflows at a narrow window', (tester) async {
      tester.view.physicalSize = const Size(940, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await pumpSettings(tester);

      for (final section in SettingsSection.values) {
        await tester.tap(find.text(section.label).first);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${section.label} overflows at 940x600',
        );
      }
    });

    testWidgets('no row overflows at an enlarged text scale', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpSettings(tester);

      for (final section in SettingsSection.values) {
        await tester.tap(find.text(section.label).first);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${section.label} overflows at 1.3x text scale',
        );
      }
    });

    testWidgets('every interactive surface carries a semantic label',
        (tester) async {
      await pumpSettings(tester);

      final handle = tester.ensureSemantics();
      await tester.tap(find.text('Appearance').first);
      await tester.pumpAndSettle();

      // Colour swatches convey their choice by name, not by hue alone.
      expect(find.bySemanticsLabel('Cobalt'), findsOneWidget);
      expect(find.bySemanticsLabel('Jade'), findsOneWidget);

      handle.dispose();
    });

    testWidgets('changes are flushed when the page closes', (tester) async {
      final store = storeForTest();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(
              () => SettingsNotifier(store: store, budgetApplier: (_) {}),
            ),
          ],
          child: const MaterialApp(home: SettingsPage()),
        ),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsPage)),
      );
      container.read(settingsProvider.notifier).setGridSize(24);

      // Replacing the widget disposes the page, which flushes.
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pumpAndSettle();

      expect(jsonDecode(settingsFile.readAsStringSync())['gridSize'], 24);
    });
  });
}

/// Local `pow` so the contrast maths does not pull in `dart:math` for one call.
double _pow(double base, double exponent) => math.pow(base, exponent).toDouble();
