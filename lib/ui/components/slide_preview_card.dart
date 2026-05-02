import 'package:flutter/material.dart';
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/slide.dart';

/// One slide preview in the left strip: hover-revealed number badge,
/// right-click context menu for actions, and full-card drag reordering.
class SlidePreviewCard extends StatefulWidget {
  final Slide slide;
  final int index;
  final bool isSelected;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onSelect;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  final ValueChanged<int> onMove;

  const SlidePreviewCard({
    super.key,
    required this.slide,
    required this.index,
    required this.isSelected,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onSelect,
    required this.onDuplicate,
    required this.onDelete,
    required this.onMove,
  });

  @override
  State<SlidePreviewCard> createState() => _SlidePreviewCardState();
}

class _SlidePreviewCardState extends State<SlidePreviewCard> {
  bool _hovering = false;

  void _showContextMenu(Offset position) {
    // The menu anchors in overlay space, so the global tap position must be
    // converted first or the popup drifts away from the cursor.
    final RenderBox overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final Offset local = overlay.globalToLocal(position);
    final Size screenSize = overlay.size;
    const Size menuSize = Size(150, 160);
    final Rect anchor = Rect.fromLTWH(
      local.dx.clamp(0.0, (screenSize.width - menuSize.width).clamp(0.0, double.infinity)),
      local.dy.clamp(0.0, (screenSize.height - menuSize.height).clamp(0.0, double.infinity)),
      1,
      1,
    );
    showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(anchor, Offset.zero & screenSize),
      items: [
        const PopupMenuItem(
          value: 'duplicate',
          height: 36,
          child: Row(
            children: [
              Icon(Icons.copy_rounded, size: 15),
              SizedBox(width: 8),
              Text('Duplicate', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'up',
          enabled: widget.canMoveUp,
          height: 36,
          child: const Row(
            children: [
              Icon(Icons.arrow_upward_rounded, size: 15),
              SizedBox(width: 8),
              Text('Move up', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'down',
          enabled: widget.canMoveDown,
          height: 36,
          child: const Row(
            children: [
              Icon(Icons.arrow_downward_rounded, size: 15),
              SizedBox(width: 8),
              Text('Move down', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'delete',
          height: 36,
          child: Row(
            children: [
              Icon(Icons.delete_outline, size: 15, color: Colors.redAccent),
              SizedBox(width: 8),
              Text('Delete slide',
                  style: TextStyle(fontSize: 12, color: Colors.redAccent)),
            ],
          ),
        ),
      ],
    ).then((choice) {
      switch (choice) {
        case 'duplicate':
          widget.onDuplicate();
        case 'up':
          widget.onMove(widget.index - 1);
        case 'down':
          widget.onMove(widget.index + 1);
        case 'delete':
          widget.onDelete();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() => _hovering = false),
        child: GestureDetector(
          onSecondaryTapUp: (details) =>
              _showContextMenu(details.globalPosition),
          child: InkWell(
            onTap: widget.onSelect,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 156,
              height: 88,
              decoration: BoxDecoration(
                color: parseHexColor(widget.slide.backgroundColorHex),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: widget.isSelected
                      ? Colors.blueAccent
                      : Colors.grey.shade800,
                  width: widget.isSelected ? 2 : 1,
                ),
                boxShadow: _hovering
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.4),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: widget.slide.thumbnailBytes != null
                          ? Image.memory(
                              widget.slide.thumbnailBytes!,
                              fit: BoxFit.cover,
                            )
                          : Center(
                              child: Text(
                                '${widget.index + 1}. ${widget.slide.title}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                    ),
                    // Slide number appears only while hovered.
                    if (_hovering)
                      Positioned(
                        left: 6,
                        top: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${widget.index + 1}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
