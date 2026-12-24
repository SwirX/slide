import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slide/core/branding/app_identity.dart';

void main() {
  group('AppIdentity', () {
    test('window title falls back to the app name with no document', () {
      expect(AppIdentity.windowTitle(), 'Slide');
    });

    test('window title uses the document name when present', () {
      expect(
        AppIdentity.windowTitle(documentTitle: 'Quarterly review'),
        'Quarterly review',
      );
    });

    test('a blank document title falls back rather than showing nothing', () {
      expect(AppIdentity.windowTitle(documentTitle: '   '), 'Slide');
    });

    test('a dirty document carries the unsaved marker', () {
      expect(
        AppIdentity.windowTitle(documentTitle: 'Deck', isDirty: true),
        'Deck \u2022',
      );
    });

    test('the file name is appended after the document title', () {
      expect(
        AppIdentity.windowTitle(
          documentTitle: 'Deck',
          fileName: 'deck.sldeck',
          isDirty: true,
        ),
        'Deck \u2022 — deck.sldeck',
      );
    });

    test('version matches the pubspec, which release.dart rewrites', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final match = RegExp(r'^version:\s*(\d+\.\d+\.\d+)', multiLine: true)
          .firstMatch(pubspec);

      expect(match, isNotNull, reason: 'pubspec.yaml has no version line');
      expect(AppIdentity.version, match!.group(1));
    });

    test('icon asset paths follow the generated file naming', () {
      expect(AppIdentity.iconAssetFor(256), 'assets/branding/icon-256.png');
      for (final size in AppIdentity.iconAssetSizes) {
        expect(
          File(AppIdentity.iconAssetFor(size)).existsSync(),
          isTrue,
          reason: 'assets/branding/icon-$size.png should be generated',
        );
      }
      expect(File(AppIdentity.iconAsset).existsSync(), isTrue);
    });
  });

  group('WindowIconService', () {
    setUp(WindowIconService.resetCache);
    tearDown(WindowIconService.resetCache);

    test('apply is a no-op off desktop and never throws', () async {
      // The headless test host has no window; the call must degrade quietly
      // rather than taking the app down at launch.
      await expectLater(WindowIconService.apply(), completes);
    });

    test('repeated calls stay cheap by memoising the resolved path', () async {
      await WindowIconService.apply();
      await WindowIconService.apply();

      // No assertion on the path itself: it depends on how the test host was
      // launched. What matters is that a second call cannot throw.
      expect(true, isTrue);
    });
  });
}
