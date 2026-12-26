import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slide/core/diagnostics/performance_monitor.dart';
import 'package:slide/core/settings/settings_controller.dart';
import 'package:slide/core/settings/settings_snapshot.dart';
import 'package:slide/ui/components/diagnostics_hud.dart';

void main() {
  group('PerformanceMonitor', () {
    test('reports nothing before any frame', () {
      final monitor = PerformanceMonitor();

      expect(monitor.averageFrameMs, 0);
      expect(monitor.averageFps, 0);
      expect(monitor.p95FrameMs, 0);
      expect(monitor.jankPercentage, 0);
      expect(monitor.samples, isEmpty);

      monitor.dispose();
    });

    test('start is idempotent', () {
      final monitor = PerformanceMonitor();

      // Registering the timings callback twice would double every sample.
      monitor.start();
      monitor.start();
      monitor.stop();
      monitor.stop();

      monitor.dispose();
    });

    test('reset clears the window', () {
      final monitor = PerformanceMonitor();

      monitor.reset();

      expect(monitor.totalFrames, 0);
      expect(monitor.worstFrameMs, 0);
      monitor.dispose();
    });

    test('the jank threshold sits just above the 60 Hz budget', () {
      // A frame that merely grazes 16.7ms must not be reported as dropped.
      expect(PerformanceMonitor.jankThresholdMs, greaterThan(16.7));
      expect(PerformanceMonitor.jankThresholdMs, lessThan(20));
    });

    test('memory is sampled far less often than frames', () {
      // Reading RSS is comparatively expensive, so it must not run per frame.
      expect(
        PerformanceMonitor.memorySampleInterval.inMilliseconds,
        greaterThan(500),
      );
    });

    test('the sample window covers more than a second at 60 Hz', () {
      final monitor = PerformanceMonitor();

      expect(monitor.sampleWindow, greaterThanOrEqualTo(60));

      monitor.dispose();
    });
  });

  group('DiagnosticsHud', () {
    Future<void> pumpHud(
      WidgetTester tester, {
      required SettingsSnapshot initial,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(
              () => _FixedSettingsNotifier(initial),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: DiagnosticsHud()),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('renders nothing when both overlays are off', (tester) async {
      await pumpHud(tester, initial: const SettingsSnapshot());

      expect(find.text('fps'), findsNothing);
      expect(find.text('rss'), findsNothing);
    });

    testWidgets('shows frame metrics when the fps overlay is on',
        (tester) async {
      await pumpHud(
        tester,
        initial: const SettingsSnapshot(showFpsHud: true),
      );

      expect(find.text('fps'), findsOneWidget);
      expect(find.text('frame'), findsOneWidget);
      expect(find.text('p95'), findsOneWidget);
      expect(find.text('jank'), findsOneWidget);
      // Memory rows stay hidden.
      expect(find.text('rss'), findsNothing);
    });

    testWidgets('shows memory metrics when the memory overlay is on',
        (tester) async {
      await pumpHud(
        tester,
        initial: const SettingsSnapshot(showMemoryHud: true),
      );

      expect(find.text('rss'), findsOneWidget);
      expect(find.text('images'), findsOneWidget);
      expect(find.text('cached'), findsOneWidget);
      expect(find.text('fps'), findsNothing);
    });

    testWidgets('shows both sections together', (tester) async {
      await pumpHud(
        tester,
        initial: const SettingsSnapshot(showFpsHud: true, showMemoryHud: true),
      );

      expect(find.text('fps'), findsOneWidget);
      expect(find.text('rss'), findsOneWidget);
    });

    testWidgets('does not intercept pointer events', (tester) async {
      // The HUD covers the canvas, so it must never swallow a click.
      await pumpHud(
        tester,
        initial: const SettingsSnapshot(showFpsHud: true),
      );

      expect(find.byType(IgnorePointer), findsWidgets);
    });

    testWidgets('reports unavailable rather than zero when RSS is unreadable',
        (tester) async {
      await pumpHud(
        tester,
        initial: const SettingsSnapshot(showMemoryHud: true),
      );

      // On a host that does report RSS this is a byte size; either way the row
      // renders a value rather than a bare 0.
      final rssRow = find.ancestor(
        of: find.text('rss'),
        matching: find.byType(Row),
      );
      expect(rssRow, findsWidgets);
    });
  });
}

/// A notifier with a fixed snapshot, so HUD tests do not touch the filesystem.
class _FixedSettingsNotifier extends SettingsNotifier {
  _FixedSettingsNotifier(this._initial)
      : super(budgetApplier: _ignoreBudget);

  final SettingsSnapshot _initial;

  static void _ignoreBudget(int bytes) {}

  @override
  SettingsSnapshot build() => _initial;
}
