import 'package:flutter/material.dart' hide Element;
import 'package:slide/document/models/element.dart';
import 'package:slide/ui/components/sidebar/layer_labels.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/theme/design_v2.dart';

/// One layer in the layers list.
///
/// Double-click or the rename action turns the label into an inline field.
/// Hover reveals visibility, lock and overflow controls; a locked or hidden
/// layer keeps its state icon visible at rest so its status reads without
/// hovering.
class LayerTile extends StatefulWidget {
  const LayerTile({
    super.key,
    required this.element,
    required this.selected,
    required this.onTap,
    required this.onRename,
    required this.onDuplicate,
    required this.onDelete,
    this.onToggleVisibility,
    this.onToggleLock,
    this.hidden = false,
    this.locked = false,
  });

  final Element element;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<String> onRename;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  final VoidCallback? onToggleVisibility;
  final VoidCallback? onToggleLock;
  final bool hidden;
  final bool locked;

  @override
  State<LayerTile> createState() => _LayerTileState();
}

class _LayerTileState extends State<LayerTile> {
  bool _hovered = false;
  bool _editing = false;
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _beginEdit() {
    setState(() {
      _editing = true;
      _controller.text = autoLabel(widget.element);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    });
  }

  void _commit() {
    final value = _controller.text.trim();
    setState(() => _editing = false);
    _focusNode.unfocus();
    if (value.isNotEmpty && value != autoLabel(widget.element)) {
      widget.onRename(value);
    }
  }

  Future<void> _showMenu(Offset position) async {
    final choice = await showDsMenu<String>(
      context: context,
      position: position,
      entries: [
        const MenuEntry('rename', 'Rename', icon: Icons.edit_outlined),
        const MenuEntry('duplicate', 'Duplicate', icon: Icons.copy_rounded),
        if (widget.onToggleVisibility != null)
          MenuEntry(
            'visibility',
            widget.hidden ? 'Show' : 'Hide',
            icon: widget.hidden
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
        if (widget.onToggleLock != null)
          MenuEntry(
            'lock',
            widget.locked ? 'Unlock' : 'Lock',
            icon: widget.locked
                ? Icons.lock_open_rounded
                : Icons.lock_outline_rounded,
          ),
        const MenuBreak(),
        const MenuEntry(
          'delete',
          'Delete',
          icon: Icons.delete_outline_rounded,
          danger: true,
        ),
      ],
    );
    switch (choice) {
      case 'rename':
        _beginEdit();
      case 'duplicate':
        widget.onDuplicate();
      case 'visibility':
        widget.onToggleVisibility?.call();
      case 'lock':
        widget.onToggleLock?.call();
      case 'delete':
        widget.onDelete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dimmed = widget.hidden;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _editing ? null : widget.onTap,
        onDoubleTap: _beginEdit,
        onSecondaryTapUp: (details) => _showMenu(details.globalPosition),
        child: AnimatedContainer(
          duration: Motion.hover,
          curve: Motion.out,
          height: Ds2.rowHeight,
          margin: const EdgeInsets.symmetric(vertical: 1),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: widget.selected
                ? Ds.accentSoft
                : _hovered
                    ? Ds.hover
                    : null,
            borderRadius: BorderRadius.circular(Ds.rMd + 1),
            border: Border.all(
              color: widget.selected ? Ds.accent.withValues(alpha: 0.5) : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Opacity(
                opacity: dimmed ? 0.4 : 1,
                child: Icon(
                  iconFor(widget.element),
                  size: 14,
                  color: widget.selected ? Ds.accent : Ds.textTertiary,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _editing
                    ? TextField(
                        controller: _controller,
                        focusNode: _focusNode,
                        style: Ds2.rowLabel,
                        cursorColor: Ds.accent,
                        cursorWidth: 1.5,
                        decoration: const InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                        onSubmitted: (_) => _commit(),
                        onTapOutside: (_) => _commit(),
                      )
                    : Opacity(
                        opacity: dimmed ? 0.5 : 1,
                        child: Text(
                          autoLabel(widget.element),
                          overflow: TextOverflow.ellipsis,
                          style: Ds2.rowLabel.copyWith(
                            fontWeight: widget.selected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: widget.selected
                                ? Ds.textPrimary
                                : Ds.textSecondary,
                            decoration:
                                widget.locked ? TextDecoration.none : null,
                          ),
                        ),
                      ),
              ),
              if (!_editing) _trailing(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _trailing() {
    // At rest, a locked or hidden layer shows its status icon so the state is
    // legible without hovering. On hover, the full control set appears.
    if (!_hovered) {
      final badges = <Widget>[
        if (widget.locked)
          const Icon(Icons.lock_outline_rounded,
              size: 12, color: Ds.textTertiary),
        if (widget.hidden)
          const Icon(Icons.visibility_off_outlined,
              size: 12, color: Ds.textTertiary),
      ];
      if (badges.isEmpty) return const SizedBox.shrink();
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final badge in badges) ...[
            badge,
            const SizedBox(width: 4),
          ],
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.onToggleVisibility != null)
          GhostIconButton(
            icon: widget.hidden
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            size: 22,
            iconSize: 13,
            tooltip: widget.hidden ? 'Show' : 'Hide',
            onTap: widget.onToggleVisibility,
          ),
        if (widget.onToggleLock != null)
          GhostIconButton(
            icon: widget.locked
                ? Icons.lock_rounded
                : Icons.lock_open_rounded,
            size: 22,
            iconSize: 13,
            tooltip: widget.locked ? 'Unlock' : 'Lock',
            onTap: widget.onToggleLock,
          ),
        GhostIconButton(
          icon: Icons.more_horiz_rounded,
          size: 22,
          iconSize: 14,
          tooltip: 'More',
          onTap: () {
            final box = context.findRenderObject() as RenderBox?;
            final origin = box == null
                ? Offset.zero
                : box.localToGlobal(box.size.bottomLeft(Offset.zero));
            _showMenu(origin);
          },
        ),
      ],
    );
  }
}
