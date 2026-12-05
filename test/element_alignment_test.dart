import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart' show UniqueKey;
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/ui/controllers/element_alignment.dart';

ShapeElement box(double x, double y, double w, double h) =>
    ShapeElement(id: UniqueKey().toString(), shapeType: 'rectangle',
        boundingBox: [x, y, w, h]);

void main() {
  group('computeHorizontalSpacing', () {
    test('snaps when the two side gaps match within threshold', () {
      // Row: [A 0..40][ moving 64..86 ][B 112..152]: gaps 24 and 26.
      final others = [box(0, 100, 40, 40), box(112, 100, 40, 40)];
      final snap = computeHorizontalSpacing(
          box(64, 100, 22, 40).boundingBox, others);
      expect(snap, isNotNull);
      expect(snap!.gap, closeTo(25, 0.01));
      // gapL = 24 → offset +1 makes both gaps 25.
      expect(snap.offset, closeTo(1.0, 0.01));
      expect(snap.vertical, isFalse);
    });

    test('returns null when gaps disagree beyond threshold', () {
      final others = [box(0, 100, 40, 40), box(300, 100, 40, 40)];
      // gaps 10 and 220.
      expect(computeHorizontalSpacing(box(50, 100, 40, 40).boundingBox, others),
          isNull);
    });

    test('ignores neighbours in other rows', () {
      final others = [
        box(0, 400, 40, 40), // different row entirely
        box(200, 100, 40, 40),
      ];
      // Only a right neighbour overlaps vertically → no pair, no snap.
      expect(computeHorizontalSpacing(box(120, 100, 40, 40).boundingBox, others),
          isNull);
    });

    test('badge spans between the two facing edges', () {
      final others = [box(0, 100, 40, 40), box(110, 100, 40, 40)];
      final snap =
          computeHorizontalSpacing(box(64, 100, 22, 40).boundingBox, others)!;
      expect(snap.hintRect[0], 40);
      expect(snap.hintRect[2], 70); // spans x=40..110
    });
  });

  group('computeVerticalSpacing', () {
    test('detects equal top/bottom gaps', () {
      final others = [box(100, 0, 40, 30), box(100, 130, 40, 30)];
      final snap = computeVerticalSpacing(box(100, 60, 40, 40).boundingBox,
          others);
      expect(snap, isNotNull);
      expect(snap!.vertical, isTrue);
      // gaps 30 and 30 already equal → zero offset.
      expect(snap.offset, closeTo(0, 0.01));
      expect(snap.gap, closeTo(30, 0.01));
    });
  });
}
