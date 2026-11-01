import 'package:flutter/material.dart';

import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/ui/components/inspector/widgets.dart';
import 'package:slide/ui/theme/design.dart';

/// Interactive cubic-bezier editor.
///
/// Interaction notes:
/// - A drag grabs ONE handle (the nearest at press time) and keeps it until
///   release — handles never swap mid-drag.
/// - P1 drives ease-in, P2 ease-out; both are drawn distinctly and their
///   coordinates are editable through scrub fields.
/// - The amber dot plays the curve on loop with a fading trail so speed
///   changes read as motion, not just geometry.
class BezierCurveEditor extends StatefulWidget {
  final CurveDef initial;
  final ValueChanged<CurveDef>? onChanged;

  const BezierCurveEditor({super.key, required this.initial, this.onChanged});

  @override
  State<BezierCurveEditor> createState() => _BezierCurveEditorState();
}

class _BezierCurveEditorState extends State<BezierCurveEditor>
    with SingleTickerProviderStateMixin {
  late double p1x = widget.initial.p1x;
  late double p1y = widget.initial.p1y;
  late double p2x = widget.initial.p2x;
  late double p2y = widget.initial.p2y;

  /// Handle grabbed by the current drag: 1 or 2. Nearest-handle detection
  /// happens only at drag start; without this the active handle silently
  /// switched whenever the pointer crossed the middle of the canvas.
  int? _activeHandle;

  late final AnimationController _preview =
      AnimationController(vsync: this, duration: const Duration(seconds: 1))
        ..repeat(reverse: true);

  static const double _size = 260;

  @override
  void dispose() {
    _preview.dispose();
    super.dispose();
  }

  CurveDef get curve => CurveDef(
      id: widget.initial.id,
      name: widget.initial.name,
      p1x: p1x,
      p1y: p1y,
      p2x: p2x,
      p2y: p2y);

  void _emit() => widget.onChanged?.call(curve);

  Offset _toLocal(double x, double y) =>
      Offset(x * _size, (1 - y) * _size);

  (double, double) _fromLocal(Offset l) => (
        (l.dx / _size).clamp(-0.5, 1.5).toDouble(),
        (1 - l.dy / _size).clamp(-0.5, 1.5).toDouble(),
      );

  int _nearestHandle(Offset local) {
    final d1 = (local - _toLocal(p1x, p1y)).distance;
    final d2 = (local - _toLocal(p2x, p2y)).distance;
    return d1 <= d2 ? 1 : 2;
  }

  void _dragTo(Offset local) {
    final handle = _activeHandle ??= _nearestHandle(local);
    final (nx, ny) = _fromLocal(local);
    setState(() {
      if (handle == 1) {
        // P1.x stays within the first half like CSS timing functions.
        p1x = nx.clamp(0.0, 1.0);
        p1y = ny;
      } else {
        p2x = nx.clamp(0.0, 1.0);
        p2y = ny;
      }
    });
    _emit();
  }

  void _setValues(CurveDef c) {
    setState(() {
      p1x = c.p1x;
      p1y = c.p1y;
      p2x = c.p2x;
      p2y = c.p2y;
    });
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Ds.bg,
            borderRadius: BorderRadius.circular(Ds.rMd),
            border: Border.all(color: Ds.hairline),
          ),
          child: GestureDetector(
            onPanStart: (d) => _dragTo(d.localPosition),
            onPanUpdate: (d) => _dragTo(d.localPosition),
            onPanEnd: (_) => setState(() => _activeHandle = null),
            child: CustomPaint(
              size: const Size.square(_size),
              painter: _CurvePainter(
                curve: curve,
                progress: _preview,
                activeHandle: _activeHandle,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _handleBadge(1),
            Expanded(
              child: ScrubField(
                value: p1x,
                min: 0,
                max: 1,
                pixelsPerUnit: 0.004,
                onChanged: (v) {
                  setState(() => p1x = v);
                  _emit();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ScrubField(
                value: p1y,
                min: -0.5,
                max: 1.5,
                pixelsPerUnit: 0.004,
                onChanged: (v) {
                  setState(() => p1y = v);
                  _emit();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            _handleBadge(2),
            Expanded(
              child: ScrubField(
                value: p2x,
                min: 0,
                max: 1,
                pixelsPerUnit: 0.004,
                onChanged: (v) {
                  setState(() => p2x = v);
                  _emit();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ScrubField(
                value: p2y,
                min: -0.5,
                max: 1.5,
                pixelsPerUnit: 0.004,
                onChanged: (v) {
                  setState(() => p2y = v);
                  _emit();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final preset in kBuiltInCurves)
              _PresetChip(
                label: preset.name,
                onTap: () => _setValues(preset),
              ),
          ],
        ),
      ],
    );
  }

  Widget _handleBadge(int handle) {
    final active = _activeHandle == handle;
    return Container(
      width: 26,
      height: 26,
      margin: const EdgeInsets.only(right: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active
            ? Ds.accent.withValues(alpha: 0.25)
            : Ds.raised,
        borderRadius: BorderRadius.circular(Ds.rSm),
        border: Border.all(
            color: active ? Ds.accent : Ds.hairline),
      ),
      child: Text('P$handle',
          style: TextStyle(
              fontFamily: Ds.family,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: active ? Ds.accent : Ds.textSecondary)),
    );
  }
}

class _PresetChip extends StatefulWidget {
  final String label;
  final VoidCallback onTap;

  const _PresetChip({required this.label, required this.onTap});

  @override
  State<_PresetChip> createState() => _PresetChipState();
}

class _PresetChipState extends State<_PresetChip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: _hover ? Ds.raisedHover : Ds.raised,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Ds.hairline),
          ),
          child: Text(widget.label,
              style: TextStyle(
                  fontFamily: Ds.family,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color:
                      _hover ? Ds.textPrimary : Ds.textSecondary)),
        ),
      ),
    );
  }
}

class _CurvePainter extends CustomPainter {
  final CurveDef curve;
  final Animation<double> progress;
  final int? activeHandle;

  _CurvePainter({
    required this.curve,
    required this.progress,
    required this.activeHandle,
  }) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    Offset pt(double x, double y) => Offset(x * s, (1 - y) * s);

    // Grid: quarter lines plus a stronger diagonal reference.
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      canvas.drawLine(pt(i / 4, 0), pt(i / 4, 1), grid);
      canvas.drawLine(pt(0, i / 4), pt(1, i / 4), grid);
    }
    canvas.drawLine(pt(0, 0), pt(1, 1),
        Paint()..color = Colors.white.withValues(alpha: 0.10));

    final start = pt(0, 0);
    final end = pt(1, 1);
    final h1 = pt(curve.p1x, curve.p1y);
    final h2 = pt(curve.p2x, curve.p2y);

    final handlePaint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1.2;
    canvas.drawLine(start, h1, handlePaint);
    canvas.drawLine(end, h2, handlePaint);

    final path = Path()..moveTo(start.dx, start.dy);
    path.cubicTo(h1.dx, h1.dy, h2.dx, h2.dy, end.dx, end.dy);
    canvas.drawPath(
        path,
        Paint()
          ..color = Ds.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);

    // Motion dot with a fading trail: speed changes become visible.
    final c = curve.cubic;
    for (var i = 6; i >= 1; i--) {
      final t = (progress.value - i * 0.045);
      if (t < 0 || t > 1) continue;
      final eased = c.transform(t);
      canvas.drawCircle(
          pt(t, eased),
          3.2,
          Paint()
            ..color = const Color(0xFFFFD54F)
                .withValues(alpha: 0.35 * (1 - i / 7)));
    }
    final easedT = c.transform(progress.value);
    canvas.drawCircle(pt(progress.value, easedT), 4.5,
        Paint()..color = const Color(0xFFFFD54F));

    // Handles: P1 filled, P2 hollow; the active one gets a ring.
    _drawHandle(canvas, h1, active: activeHandle == 1, filled: true);
    _drawHandle(canvas, h2, active: activeHandle == 2, filled: false);
  }

  void _drawHandle(Canvas canvas, Offset center,
      {required bool active, required bool filled}) {
    if (filled) {
      canvas.drawCircle(center, 7, Paint()..color = Colors.white);
    } else {
      canvas.drawCircle(
          center,
          7,
          Paint()
            ..color = Ds.bg
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4);
      canvas.drawCircle(center, 4, Paint()..color = Colors.white);
    }
    if (active) {
      canvas.drawCircle(
          center,
          11,
          Paint()
            ..color = Ds.accent.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
  }

  @override
  bool shouldRepaint(_CurvePainter old) =>
      old.curve != curve ||
      old.activeHandle != activeHandle ||
      old.progress != progress;
}
