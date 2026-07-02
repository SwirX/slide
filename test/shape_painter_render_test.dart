import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slide/ui/painters/shape_painter.dart';

void main() {
  testWidgets('arrow painter leaves visible pixels', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: CustomPaint(
        size: const Size(120, 2),
        painter: ShapePainter(
          shapeType: 'arrow',
          fillColor: const Color(0xFFFFFFFF),
          strokeColor: const Color(0xFFFFFFFF),
          strokeWidth: 2,
        ),
      ),
    ));
    await tester.pump();

    var lit = 0;
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final pixels = bytes!.buffer.asUint8List();
      for (var i = 0; i < pixels.length; i += 4) {
        if (pixels[i + 3] > 0) lit++;
      }
    });

    expect(lit, greaterThan(20), reason: 'arrow should paint its shaft');
  });
}
