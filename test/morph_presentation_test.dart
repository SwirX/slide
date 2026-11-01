import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/ui/pages/presentation_page.dart';
import 'package:slide/ui/components/element_content_view.dart';

void main() {
  // Regression net for the morph transition: advancing slides must leave a
  // live morph run that actually animates (positions between the endpoints
  // while it runs), not a hard cut and not a frozen first frame.
  testWidgets('morph transition interpolates paired elements', (tester) async {
    final presentation = Presentation(
      id: 'p',
      title: 'Morph probe',
      slides: [
        Slide(
          id: 's1',
          title: 'A',
          morphTransition: true,
          morphDurationMs: 450,
          elements: [
            ShapeElement(id: 'x', shapeType: 'rectangle', boundingBox: [
              0, 0, 100, 80,
            ]),
          ],
        ),
        Slide(
          id: 's2',
          title: 'B',
          elements: [
            ShapeElement(id: 'x', shapeType: 'rectangle', boundingBox: [
              500, 300, 100, 80,
            ]),
          ],
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp(
      home: PresentationPage(presentation: presentation),
    ));
    await tester.pump(const Duration(milliseconds: 50));

    // Advance to slide two; the morph should be running.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    double? midLeft;
    for (final widget in tester.widgetList<Positioned>(
      find.byType(Positioned),
    )) {
      if ((widget.width ?? 0) == 100) {
        midLeft = widget.left;
        break;
      }
    }
    expect(midLeft, isNotNull,
        reason: 'the morphing element must be on stage');
    // Strictly between the start (0) and end (500) positions.
    expect(midLeft!, greaterThan(10), reason: 'morph must have progressed');
    expect(midLeft, lessThan(490));

    // After the duration the run ends cleanly on the target pose.
    await tester.pumpAndSettle(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 30));
    double? finalLeft;
    for (final widget in tester.widgetList<Positioned>(
      find.byType(Positioned),
    )) {
      if ((widget.width ?? 0) == 100) {
        finalLeft = widget.left;
        break;
      }
    }
    expect(finalLeft, closeTo(500, 1.0));
    expect(find.byType(ElementContentView), findsWidgets);

    // The presentation must render on the same fixed design stage the
    // editor authors on (scaled to fit), not on window-sized coordinates.
    final stage = tester.widget<SizedBox>(find.byWidgetPredicate(
      (w) => w is SizedBox && w.width == 1600 && w.height == 900,
    ));
    expect(stage, isNotNull);
  });
}
