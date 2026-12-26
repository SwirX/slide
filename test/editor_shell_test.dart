import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:slide/document/models/deck_manifest.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/core/services/deck_bundle_codec.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/components/timeline/timeline_panel.dart';
import 'package:slide/ui/pages/editor_page.dart';
import 'package:slide/ui/theme/design.dart' show Ds;

void main() {
  late Directory tempDir;
  late String deckPath;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('slide_test');
    deckPath = '${tempDir.path}/shell_deck.sldeck';
    final pres = Presentation(
      id: 'p1',
      title: 'Shell Deck',
      slides: [
        Slide(
          id: 's1',
          title: 'One',
          backgroundColorHex: '#FFFFFF',
          elements: [
            TextElement.plain(
              id: 't1',
              text: 'Hello',
              boundingBox: [200, 200, 300, 80],
            ),
          ],
        ),
      ],
    );
    await DeckBundleCodec().writeBundle(pres, deckPath, mode: DeckSaveMode.full);
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<EditorPage> pumpEditor(WidgetTester tester) async {
    final page = EditorPage(initialPath: deckPath);
    tester.view.physicalSize = const Size(1680, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    // pumpWidget inside runAsync: deck loading does real file I/O, which
    // only progresses while the binding allows real async work.
    await tester.runAsync(() async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(fontFamily: Ds.family),
            home: page,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pump(const Duration(milliseconds: 250));
    return page;
  }

  testWidgets('loads a deck, selects element, applies preset, plays timeline',
      (tester) async {
    await pumpEditor(tester);

    // The loaded title shows up in the chrome.
    expect(find.text('Shell Deck'), findsOneWidget);

    // Select the text element on the canvas (tap its center). The same
    // string also appears as the layer's auto-label, so take the first.
    final helloFinder = find.text('Hello');
    expect(helloFinder, findsAtLeastNWidgets(1));
    await tester.tap(helloFinder.first);
    await tester.pump();

    // Switch to the Animate tab and let the switcher settle.
    await tester.tap(find.text('Animate'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    // Apply Fade In from the preset browser.
    await tester.tap(find.text('Fade In'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    // Selecting the Animate tab opens the keyframe timeline as one workflow,
    // so the panel is already present without a separate toolbar toggle.
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.byType(TimelinePanel), findsOneWidget);

    // A clip row appears for the animated element.
    expect(find.text('Hello'), findsWidgets); // canvas + clip label

    // Press play; frames tick without exceptions. The transport lives
    // inside the timeline panel - disambiguate from the Present button.
    final transport = find.descendant(
      of: find.byType(TimelinePanel),
      matching: find.byIcon(Icons.play_arrow_rounded),
    );
    await tester.tap(transport);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.descendant(
      of: find.byType(TimelinePanel),
      matching: find.byIcon(Icons.pause_rounded),
    ));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    // Reset playhead so the scene leaves preview mode.
    await tester.tap(find.descendant(
      of: find.byType(TimelinePanel),
      matching: find.byIcon(Icons.skip_previous_rounded),
    ));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
  });

  testWidgets('inspector tabs all render without overflow', (tester) async {
    await pumpEditor(tester);

    for (final tab in ['Design', 'Animate', 'Slide']) {
      await tester.tap(find.text(tab).last);
      await tester.pump(const Duration(milliseconds: 220));
    }

    // Collapse the inspector and reopen it from its rail.
    await tester.tap(find.byTooltip('Collapse panel').last);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byTooltip('Expand panel').last);
    await tester.pump(const Duration(milliseconds: 250));

    // Collapse the left sidebar and reopen it from its rail.
    await tester.tap(find.byTooltip('Collapse panel').first);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byTooltip('Expand panel').first);
    await tester.pump(const Duration(milliseconds: 250));

    expect(tester.takeException(), isNull);
  });
}
