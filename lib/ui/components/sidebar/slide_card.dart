import 'package:flutter/material.dart' hide Element;
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/theme/design_v2.dart';

/// One slide in the reorderable strip.
///
/// The number and the thumbnail are one hit target, so a click anywhere on the
/// row selects. A drag handle only appears on hover, keeping the resting row
/// clean while still signalling that rows reorder.
class SlideCard extends StatefulWidget {
  const SlideCard({
    super.key,
    required this.slide,
    required this.index,
    required this.selected,
    required this.onTap,
    required this.onContextMenu,
  });

  final Slide slide;
  final int index;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<Offset> onContextMenu;

  @override
  State<SlideCard> createState() => _SlideCardState();
}

class _SlideCardState extends State<SlideCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onSecondaryTapUp: (details) =>
              widget.onContextMenu(details.globalPosition),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 18,
                child: Text(
                  '${widget.index + 1}',
                  textAlign: TextAlign.center,
                  style: Ds2.monoValue.copyWith(
                    fontSize: 10.5,
                    color: widget.selected ? Ds.accent : Ds.textTertiary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: AnimatedContainer(
                  duration: Motion.hover,
                  curve: Motion.out,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(Ds.rMd + 2),
                    border: Border.all(
                      color: widget.selected
                          ? Ds.accent
                          : _hovered
                              ? Colors.white24
                              : Ds.hairline,
                      width: widget.selected ? 2 : 1,
                    ),
                    boxShadow: widget.selected
                        ? [
                            BoxShadow(
                              color: Ds.accent.withValues(alpha: 0.25),
                              blurRadius: 10,
                            ),
                          ]
                        : null,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(Ds.rMd + 1),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(
                            color: parseHexColor(widget.slide.backgroundColorHex),
                          ),
                          if (widget.slide.thumbnailBytes != null)
                            Image.memory(
                              widget.slide.thumbnailBytes!,
                              fit: BoxFit.cover,
                              gaplessPlayback: true,
                            ),
                          if (_hovered && !widget.selected)
                            const ColoredBox(color: Color(0x0FFFFFFF)),
                          if (_hovered)
                            const Align(
                              alignment: Alignment.topRight,
                              child: Padding(
                                padding: EdgeInsets.all(3),
                                child: _DragAffordance(),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The grip dots shown on a hovered slide, signalling the row reorders.
class _DragAffordance extends StatelessWidget {
  const _DragAffordance();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xCC101014),
        borderRadius: BorderRadius.circular(Ds.rSm + 1),
      ),
      child: const Icon(
        Icons.drag_indicator_rounded,
        size: 12,
        color: Ds.textSecondary,
      ),
    );
  }
}
