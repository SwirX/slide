import 'package:flutter/material.dart';
import 'package:slide/ui/controllers/element_alignment.dart';

/// Floating Figma-style context toolbar shown above the canvas while two or
/// more elements are selected, exposing relative alignment actions.
class AlignmentToolbar extends StatelessWidget {
  final bool isVisible;
  final ValueChanged<AlignMode> onAlign;

  const AlignmentToolbar({
    super.key,
    required this.isVisible,
    required this.onAlign,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSlide(
      offset: isVisible ? Offset.zero : const Offset(0, -1.6),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: isVisible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 150),
        child: Align(
          alignment: Alignment.topCenter,
          child: Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.grey[900]!.withValues(alpha: 0.97),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white12),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black38,
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _alignButton(Icons.align_horizontal_left, AlignMode.alignLeft,
                    'Align left edges'),
                _alignButton(
                    Icons.align_horizontal_center,
                    AlignMode.alignCenterH,
                    'Align horizontal centers'),
                _alignButton(Icons.align_horizontal_right, AlignMode.alignRight,
                    'Align right edges'),
                const VerticalDivider(width: 10, thickness: 1, indent: 8, endIndent: 8),
                _alignButton(Icons.align_vertical_top, AlignMode.alignTop,
                    'Align top edges'),
                _alignButton(
                    Icons.align_vertical_center,
                    AlignMode.alignCenterV,
                    'Align vertical centers'),
                _alignButton(Icons.align_vertical_bottom, AlignMode.alignBottom,
                    'Align bottom edges'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _alignButton(IconData icon, AlignMode mode, String tooltip) {
    return IconButton(
      icon: Icon(icon, size: 18, color: Colors.white70),
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      onPressed: () => onAlign(mode),
    );
  }
}
