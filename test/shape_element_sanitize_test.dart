import 'package:flutter_test/flutter_test.dart';
import 'package:slide/document/models/shape_element.dart';

void main() {
  group('sanitizeOpenBox', () {
    test('leaves canonical strips untouched', () {
      const box = [96.9, 124.0, 206.2, 2.0];
      final (out, rot) = ShapeElement.sanitizeOpenBox('arrow', box, 14.0);
      expect(out, same(box));
      expect(rot, 14.0);
    });

    test('migrates a legacy right-down drag', () {
      // Corner-to-corner: (100,100) to (300,150).
      final (box, rot) =
          ShapeElement.sanitizeOpenBox('arrow', [100.0, 100.0, 200.0, 50.0], 0);
      final length = box[2];
      expect(length, closeTo(206.15, 0.1));
      expect(box[3], 2.0);
      expect(box[0] + length / 2, closeTo(200, 0.01)); // midpoint x
      expect(box[1] + 1, closeTo(125, 0.01)); // midpoint y
      expect(rot, closeTo(14.04, 0.05));
    });

    test('migrates a legacy left-up drag with negative extents', () {
      // Corner-to-corner: (300,150) back to (100,100).
      final (box, rot) =
          ShapeElement.sanitizeOpenBox('line', [300.0, 150.0, -200.0, -50.0], 0);
      expect(box[2], closeTo(206.15, 0.1));
      expect(box[0] + box[2] / 2, closeTo(200, 0.01));
      expect(box[1] + 1, closeTo(125, 0.01));
      expect(rot, closeTo(-165.96, 0.05));
    });

    test('ignores closed shapes entirely', () {
      const box = [10.0, 20.0, -30.0, -40.0];
      final (out, _) = ShapeElement.sanitizeOpenBox('rectangle', box, 5.0);
      expect(out, same(box));
    });
  });
}
