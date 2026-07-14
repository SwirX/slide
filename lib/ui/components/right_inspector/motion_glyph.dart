import 'package:flutter/material.dart';

import 'package:slide/document/models/animation_presets.dart';
import 'package:slide/ui/theme/design.dart';

/// Hand-drawn 22x14 motion pictograms so every preset tile reads instantly
/// without shipping an icon font.
class MotionGlyph extends StatelessWidget {
  final PresetGlyph glyph;
  final Color color;
  final double size;

  const MotionGlyph(
    this.glyph, {
    super.key,
    this.color = Ds.accent,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.66,
      child: CustomPaint(painter: _MotionGlyphPainter(glyph, color)),
    );
  }
}

class _MotionGlyphPainter extends CustomPainter {
  final PresetGlyph glyph;
  final Color color;

  _MotionGlyphPainter(this.glyph, this.color);

  late final Paint p = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    switch (glyph) {
      case PresetGlyph.fade:
        p.color = color.withValues(alpha: 0.35);
        canvas.drawCircle(Offset(w * 0.30, h / 2), h * 0.32, p);
        p.color = color;
        canvas.drawCircle(Offset(w * 0.68, h / 2), h * 0.32, p);
      case PresetGlyph.rise:
        final path = Path()
          ..moveTo(w * 0.25, h * 0.85)
          ..lineTo(w * 0.55, h * 0.35)
          ..lineTo(w * 0.80, h * 0.62);
        canvas.drawPath(path, p);
        canvas.drawLine(Offset(w * 0.80, h * 0.62),
            Offset(w * 0.86, h * 0.40), p);
        canvas.drawLine(
            Offset(w * 0.80, h * 0.62), Offset(w * 0.60, h * 0.58), p);
      case PresetGlyph.flyLeft:
      case PresetGlyph.flyRight:
        final dir = glyph == PresetGlyph.flyRight ? 1 : -1;
        final midX = w * 0.5 + dir * w * 0.08;
        canvas.drawRect(
            Rect.fromLTWH(midX - w * 0.16, h * 0.28, w * 0.36, h * 0.44), p);
        canvas.drawLine(Offset(w * 0.12, h * 0.5),
            Offset(w * 0.5 - dir * w * 0.02, h * 0.5), p);
        canvas.drawLine(
            Offset(w * 0.5 - dir * w * 0.02, h * 0.5),
            Offset(dir > 0 ? w * 0.40 : w * 0.26, h * 0.38),
            p);
      case PresetGlyph.drop:
        canvas.drawLine(Offset(w * 0.5, h * 0.06), Offset(w * 0.5, h * 0.55), p);
        canvas.drawLine(
            Offset(w * 0.5, h * 0.55), Offset(w * 0.38, h * 0.42), p);
        canvas.drawCircle(Offset(w * 0.5, h * 0.82), h * 0.10, p);
      case PresetGlyph.zoom:
        canvas.drawRect(
            Rect.fromLTWH(w * 0.18, h * 0.34, w * 0.30, h * 0.36), p);
        p.color = color.withValues(alpha: 0.45);
        canvas.drawRect(
            Rect.fromLTWH(w * 0.52, h * 0.14, w * 0.34, h * 0.72), p);
      case PresetGlyph.spin:
        canvas.drawArc(
            Rect.fromLTWH(w * 0.22, h * 0.12, w * 0.56, h * 0.76),
            0.6,
            4.4,
            false,
            p);
        canvas.drawLine(Offset(w * 0.76, h * 0.28), Offset(w * 0.78, h * 0.46), p);
      case PresetGlyph.bounce:
        final path = Path()
          ..moveTo(w * 0.10, h * 0.20)
          ..quadraticBezierTo(w * 0.30, h * 0.95, w * 0.50, h * 0.42)
          ..quadraticBezierTo(w * 0.66, h * 0.95, w * 0.88, h * 0.52);
        canvas.drawPath(path, p);
      case PresetGlyph.wipe:
        canvas.drawRect(
            Rect.fromLTWH(w * 0.14, h * 0.24, w * 0.72, h * 0.54), p);
        p.style = PaintingStyle.fill;
        p.color = color.withValues(alpha: 0.5);
        canvas.drawRect(
            Rect.fromLTWH(w * 0.16, h * 0.27, w * 0.30, h * 0.48), p);
      case PresetGlyph.fall:
        canvas.drawLine(Offset(w * 0.5, h * 0.10), Offset(w * 0.5, h * 0.70), p);
        p.color = color.withValues(alpha: 0.4);
        canvas.drawCircle(Offset(w * 0.5, h * 0.85), h * 0.09, p);
      case PresetGlyph.shrink:
        canvas.drawRect(
            Rect.fromLTWH(w * 0.14, h * 0.14, w * 0.72, h * 0.74), p);
        p.color = color.withValues(alpha: 0.5);
        canvas.drawRect(
            Rect.fromLTWH(w * 0.36, h * 0.36, w * 0.28, h * 0.30), p);
      case PresetGlyph.pulse:
        canvas.drawCircle(Offset(w / 2, h / 2), h * 0.20, p);
        p.color = color.withValues(alpha: 0.45);
        canvas.drawCircle(Offset(w / 2, h / 2), h * 0.38, p);
      case PresetGlyph.shake:
        final path = Path()
          ..moveTo(w * 0.08, h * 0.55)
          ..lineTo(w * 0.26, h * 0.25)
          ..lineTo(w * 0.44, h * 0.75)
          ..lineTo(w * 0.62, h * 0.30)
          ..lineTo(w * 0.80, h * 0.62);
        canvas.drawPath(path, p);
      case PresetGlyph.wobble:
        final path = Path()
          ..moveTo(w * 0.10, h * 0.65)
          ..quadraticBezierTo(w * 0.30, h * 0.05, w * 0.50, h * 0.55)
          ..quadraticBezierTo(w * 0.70, h * 0.95, w * 0.90, h * 0.40);
        canvas.drawPath(path, p);
      case PresetGlyph.blink:
        canvas.drawLine(Offset(w * 0.2, h * 0.7), Offset(w * 0.45, h * 0.2), p);
        canvas.drawLine(Offset(w * 0.55, h * 0.7), Offset(w * 0.8, h * 0.2), p);
      case PresetGlyph.nudge:
        canvas.drawLine(Offset(w * 0.12, h * 0.5), Offset(w * 0.62, h * 0.5), p);
        canvas.drawLine(
            Offset(w * 0.62, h * 0.5), Offset(w * 0.50, h * 0.36), p);
        canvas.drawLine(
            Offset(w * 0.62, h * 0.5), Offset(w * 0.50, h * 0.64), p);
        canvas.drawLine(Offset(w * 0.84, h * 0.3), Offset(w * 0.84, h * 0.7), p);
    }
  }

  @override
  bool shouldRepaint(covariant _MotionGlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}
