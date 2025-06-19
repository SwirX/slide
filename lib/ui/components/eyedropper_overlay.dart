import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:slide/core/services/canvas_color_sampler.dart';

/// Full-canvas overlay for eyedropper mode: hover shows a live swatch and
/// hex readout, click commits the sampled color, Escape or right-click cancels.
class EyedropperOverlay extends StatefulWidget {
  final CanvasColorSampler sampler;
  final ValueChanged<Color> onPick;
  final VoidCallback onCancel;

  const EyedropperOverlay({
    super.key,
    required this.sampler,
    required this.onPick,
    required this.onCancel,
  });

  @override
  State<EyedropperOverlay> createState() => _EyedropperOverlayState();
}

class _EyedropperOverlayState extends State<EyedropperOverlay> {
  Offset? _hoverPosition;

  Color? _hoveredColor() {
    final position = _hoverPosition;
    if (position == null) return null;
    return widget.sampler.sampleAt(position);
  }

  void _commitPick(Offset localPosition) {
    final Color? color = widget.sampler.sampleAt(localPosition);
    if (color != null) {
      widget.onPick(color);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color? hovered = _hoveredColor();

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onCancel,
      },
      child: Focus(
        autofocus: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.precise,
          onHover: (event) => setState(() => _hoverPosition = event.localPosition),
          onExit: (_) => setState(() => _hoverPosition = null),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) => _commitPick(details.localPosition),
            onSecondaryTapUp: (_) => widget.onCancel(),
            onPanCancel: widget.onCancel,
            child: CustomPaint(
              painter: _EyedropperPainter(hoverPosition: _hoverPosition, hoveredColor: hovered),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}

class _EyedropperPainter extends CustomPainter {
  final Offset? hoverPosition;
  final Color? hoveredColor;

  _EyedropperPainter({required this.hoverPosition, required this.hoveredColor});

  @override
  void paint(Canvas canvas, Size size) {
    if (hoverPosition == null || hoveredColor == null) return;

    const double swatchRadius = 14;
    canvas.drawCircle(
      hoverPosition!,
      swatchRadius,
      Paint()..color = hoveredColor!,
    );
    canvas.drawCircle(
      hoverPosition!,
      swatchRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
    canvas.drawCircle(
      hoverPosition!,
      swatchRadius + 1.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black54,
    );

    _drawReadoutBadge(canvas, size, hoveredColor!);
  }

  void _drawReadoutBadge(Canvas canvas, Size canvasSize, Color color) {
    const String label = 'Click to pick · Esc to cancel';
    const TextStyle style = TextStyle(fontSize: 11, color: Colors.white);

    final TextPainter textPainter = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: TextDirection.ltr,
    )..layout();

    const double paddingH = 10;
    const double badgeHeight = 26;
    final double badgeWidth = textPainter.width + paddingH * 2;

    double left = math.max(4, hoverPosition!.dx - badgeWidth / 2);
    left = math.min(left, canvasSize.width - badgeWidth - 4);
    double top = hoverPosition!.dy + 24;
    if (top + badgeHeight > canvasSize.height - 4) {
      top = hoverPosition!.dy - badgeHeight - 24;
    }

    final Rect badgeRect = Rect.fromLTWH(left, top, badgeWidth, badgeHeight);
    final RRect badgeRRect =
        RRect.fromRectAndRadius(badgeRect, const Radius.circular(6));

    canvas.drawRRect(
      badgeRRect,
      Paint()..color = Colors.grey[900]!.withValues(alpha: 0.95),
    );
    textPainter.paint(
      canvas,
      Offset(left + paddingH, top + (badgeHeight - textPainter.height) / 2),
    );

    canvas.drawRect(
      Rect.fromLTWH(left, top + badgeHeight - 3, badgeWidth, 3),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_EyedropperPainter oldDelegate) =>
      oldDelegate.hoverPosition != hoverPosition ||
      oldDelegate.hoveredColor != hoveredColor;
}
