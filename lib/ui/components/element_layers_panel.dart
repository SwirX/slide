import 'package:flutter/material.dart' hide Element;
import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/smartart/smart_art_element.dart';
import 'package:slide/document/models/table/table_element.dart';
import 'package:slide/document/models/text_element.dart';

/// Left-side list of everything on the current slide, topmost first.
/// Supports inline rename (double-click), selection sync, drag reordering
/// and quick actions via hover icons or right-click menu.
class ElementLayersPanel extends StatelessWidget {
  final List<Element> elements;
  final List<String> selectedIds;
  final ValueChanged<String> onSelect;
  final void Function(String id, String name) onRename;
  final void Function(int fromModel, int toModel) onReorder;
  final ValueChanged<String> onDuplicate;
  final ValueChanged<String> onDelete;

  const ElementLayersPanel({
    super.key,
    required this.elements,
    required this.selectedIds,
    required this.onSelect,
    required this.onRename,
    required this.onReorder,
    required this.onDuplicate,
    required this.onDelete,
  });

  static String autoLabel(Element e) {
    if (e.name != null && e.name!.trim().isNotEmpty) return e.name!;
    switch (e.type) {
      case ElementType.text:
        final text = (e as TextElement).text.trim();
        return text.isEmpty ? 'Text' : text;
      case ElementType.image:
        return 'Image';
      case ElementType.pen:
        return 'Drawing';
      case ElementType.group:
        return 'Group (${(e as GroupElement).elements.length})';
      case ElementType.video:
        return 'Video';
      case ElementType.audio:
        return 'Audio';
      case ElementType.shape:
        final shape = e as ShapeElement;
        return shape.shapeType[0].toUpperCase() + shape.shapeType.substring(1);
      case ElementType.table:
        final table = e as TableElement;
        return 'Table ${table.rowCount}x${table.columnCount}';
      case ElementType.chart:
        return '${(e as ChartElement).chartType.label} chart';
      case ElementType.smartArt:
        return '${(e as SmartArtElement).layoutId.label} diagram';
    }
  }

  static IconData _iconFor(Element e) {
    switch (e.type) {
      case ElementType.text:
        return Icons.text_fields;
      case ElementType.image:
        return Icons.image_outlined;
      case ElementType.pen:
        return Icons.gesture;
      case ElementType.group:
        return Icons.category_outlined;
      case ElementType.video:
        return Icons.movie_outlined;
      case ElementType.audio:
        return Icons.music_note_outlined;
      case ElementType.shape:
        switch ((e as ShapeElement).shapeType) {
          case 'circle':
            return Icons.circle_outlined;
          case 'triangle':
            return Icons.change_history_outlined;
          case 'star':
            return Icons.star_border;
          case 'line':
            return Icons.horizontal_rule;
          case 'arrow':
            return Icons.arrow_forward;
          default:
            return Icons.crop_square;
        }
      case ElementType.table:
        return Icons.table_chart_outlined;
      case ElementType.chart:
        return Icons.bar_chart_rounded;
      case ElementType.smartArt:
        return Icons.account_tree_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Model order is bottom-first; display topmost layer first.
    final display = elements.reversed.toList();
    final n = elements.length;
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
      itemCount: n,
      onReorder: (oldIndex, newIndex) {
        final fromModel = n - 1 - oldIndex;
        final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
        final toModel = n - 1 - target;
        onReorder(fromModel.clamp(0, n - 1), toModel.clamp(0, n - 1));
      },
      proxyDecorator: (child, index, animation) => AnimatedBuilder(
        animation: animation,
        builder: (context, _) => Material(
          color: Colors.transparent,
          child: Transform.scale(
            scale: 1.03 + 0.03 * animation.value,
            child: child,
          ),
        ),
      ),
      itemBuilder: (context, displayIndex) {
        final element = display[displayIndex];
        return _LayerRow(
          key: ValueKey('layer-${element.id}'),
          index: displayIndex,
          label: autoLabel(element),
          icon: _iconFor(element),
          selected: selectedIds.contains(element.id),
          onTap: () => onSelect(element.id),
          onRename: (name) => onRename(element.id, name),
          onDuplicate: () => onDuplicate(element.id),
          onDelete: () => onDelete(element.id),
        );
      },
    );
  }
}

class _LayerRow extends StatefulWidget {
  final int index;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<String> onRename;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  const _LayerRow({
    super.key,
    required this.index,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    required this.onRename,
    required this.onDuplicate,
    required this.onDelete,
  });

  @override
  State<_LayerRow> createState() => _LayerRowState();
}

class _LayerRowState extends State<_LayerRow> {
  bool _hovering = false;
  bool _editing = false;
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _beginEdit() {
    setState(() {
      _editing = true;
      _controller.text = widget.label;
    });
  }

  void _commitEdit() {
    final value = _controller.text.trim();
    setState(() => _editing = false);
    if (value.isNotEmpty && value != widget.label) {
      widget.onRename(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ReorderableDragStartListener(
      index: widget.index,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() => _hovering = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _editing ? null : widget.onTap,
          onDoubleTap: _beginEdit,
          onSecondaryTapUp: (details) => _showMenu(details.globalPosition),
          child: Container(
            height: 32,
            margin: const EdgeInsets.symmetric(vertical: 1.5),
            padding: const EdgeInsets.only(left: 8, right: 4),
            decoration: BoxDecoration(
              color: widget.selected
                  ? Colors.blueAccent.withValues(alpha: 0.22)
                  : _hovering
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color:
                    widget.selected ? Colors.blueAccent : Colors.transparent,
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Icon(widget.icon,
                    size: 14,
                    color:
                        widget.selected ? Colors.blueAccent : Colors.white60),
                const SizedBox(width: 8),
                Expanded(
                  child: _editing
                      ? TextField(
                          controller: _controller,
                          focusNode: _focusNode,
                          autofocus: true,
                          style: const TextStyle(
                              fontSize: 12, color: Colors.white),
                          decoration: const InputDecoration(
                              isDense: true, border: InputBorder.none),
                          onSubmitted: (_) => _commitEdit(),
                        )
                      : Text(
                          widget.label,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color:
                                widget.selected ? Colors.white : Colors.white70,
                          ),
                        ),
                ),
                if (_hovering && !_editing) ...[
                  InkWell(
                    onTap: _beginEdit,
                    borderRadius: BorderRadius.circular(5),
                    child: const Icon(Icons.edit_outlined,
                        size: 13, color: Colors.white38),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: widget.onDuplicate,
                    borderRadius: BorderRadius.circular(5),
                    child: const Icon(Icons.copy_rounded,
                        size: 13, color: Colors.white38),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: widget.onDelete,
                    borderRadius: BorderRadius.circular(5),
                    child: const Icon(Icons.delete_outline,
                        size: 13, color: Colors.redAccent),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showMenu(Offset position) {
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(position.dx, position.dy, 10, 10),
      items: const [
        PopupMenuItem(
          value: 'rename',
          height: 34,
          child: Row(children: [
            Icon(Icons.edit_outlined, size: 14),
            SizedBox(width: 8),
            Text('Rename', style: TextStyle(fontSize: 12)),
          ]),
        ),
        PopupMenuItem(
          value: 'duplicate',
          height: 34,
          child: Row(children: [
            Icon(Icons.copy_rounded, size: 14),
            SizedBox(width: 8),
            Text('Duplicate', style: TextStyle(fontSize: 12)),
          ]),
        ),
        PopupMenuItem(
          value: 'delete',
          height: 34,
          child: Row(children: [
            Icon(Icons.delete_outline, size: 14, color: Colors.redAccent),
            SizedBox(width: 8),
            Text('Delete',
                style: TextStyle(fontSize: 12, color: Colors.redAccent)),
          ]),
        ),
      ],
    ).then((choice) {
      switch (choice) {
        case 'rename':
          _beginEdit();
        case 'duplicate':
          widget.onDuplicate();
        case 'delete':
          widget.onDelete();
      }
    });
  }
}
