import 'package:flutter/material.dart';

/// Figma-style zoom indicator pinned to the bottom-right of the workspace:
/// percentage readout with zoom in/out and reset-to-fit controls.
class ZoomHud extends StatelessWidget {
  final TransformationController transformationController;

  const ZoomHud({super.key, required this.transformationController});

  static const double minScale = 0.25;
  static const double maxScale = 4.0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: transformationController,
      builder: (context, _) {
        final double scale =
            transformationController.value.getMaxScaleOnAxis();
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.grey[900]!.withValues(alpha: 0.97),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white12),
            boxShadow: const [
              BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 3)),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.remove, size: 16, color: Colors.white70),
                tooltip: 'Zoom out',
                visualDensity: VisualDensity.compact,
                onPressed:
                    scale > minScale + 0.01 ? () => _zoomBy(1 / 1.25) : null,
              ),
              SizedBox(
                width: 46,
                child: Text(
                  '${(scale * 100).round()}%',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add, size: 16, color: Colors.white70),
                tooltip: 'Zoom in',
                visualDensity: VisualDensity.compact,
                onPressed:
                    scale < maxScale - 0.01 ? () => _zoomBy(1.25) : null,
              ),
              IconButton(
                icon: const Icon(Icons.fit_screen, size: 16, color: Colors.white70),
                tooltip: 'Reset to fit (100%)',
                visualDensity: VisualDensity.compact,
                onPressed: () => _animateTo(1.0),
              ),
            ],
          ),
        );
      },
    );
  }

  void _zoomBy(double factor) {
    final Matrix4 current = transformationController.value.clone();
    final double nextScale =
        (current.getMaxScaleOnAxis() * factor).clamp(minScale, maxScale);
    _animateTo(nextScale);
  }

  void _animateTo(double targetScale) {
    final double currentScale = transformationController.value.getMaxScaleOnAxis();
    if (currentScale == targetScale) {
      // Still recenters the viewport so "fit" also pans back home.
      transformationController.value = Matrix4.identity();
      return;
    }
    final Matrix4 next = Matrix4.identity()
      ..scaleByDouble(targetScale, targetScale, 1.0, 1.0);
    transformationController.value = next;
  }
}
