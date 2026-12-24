import 'package:flutter/material.dart' hide Element;


import 'package:slide/core/constants/enums.dart';
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/smartart/smart_art_element.dart';
import 'package:slide/document/models/table/table_element.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/theme/design.dart';

/// Left chrome: slide filmstrip on top, layer stack below. Both sections
/// share the same quiet card language - hairlines instead of borders,
/// selection as a soft accent wash.
class LeftSidebar extends StatefulWidget {
  final PresentationData data;
  final VoidCallback onCollapse;

  const LeftSidebar({
    super.key,
    required this.data,
    required this.onCollapse,
  });

  @override
  State<LeftSidebar> createState() => _LeftSidebarState();
}

/// Everything the sidebar needs, gathered by the editor page so this widget
/// stays presentational.
class PresentationData {
  final List<Slide> slides;
  final Slide? currentSlide;
  final int currentSlideIndex;
  final List<Element> elements;
  final List<String> selectedIds;

  final ValueChanged<int> onSelectSlide;
  final VoidCallback onAddSlide;
  final void Function(int index) onDuplicateSlide;
  final void Function(int index) onDeleteSlide;
  final void Function(int from, int to) onMoveSlide;

  final ValueChanged<String> onSelectElement;
  final void Function(String id, String name) onRenameElement;
  final void Function(int fromModel, int toModel) onReorderElements;
  final ValueChanged<String> onDuplicateElement;
  final ValueChanged<String> onDeleteElement;

  const PresentationData({
    required this.slides,
    required this.currentSlide,
    required this.currentSlideIndex,
    required this.elements,
    required this.selectedIds,
    required this.onSelectSlide,
    required this.onAddSlide,
    required this.onDuplicateSlide,
    required this.onDeleteSlide,
    required this.onMoveSlide,
    required this.onSelectElement,
    required this.onRenameElement,
    required this.onReorderElements,
    required this.onDuplicateElement,
    required this.onDeleteElement,
  });
}

class _LeftSidebarState extends State<LeftSidebar> {
  bool _layersExpanded = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---------------------------------------------------------- slides
        SectionHeader(
          'Slides',
          trailing: [
            GhostIconButton(
              icon: Icons.add_rounded,
              tooltip: 'Add slide',
              size: 22,
              iconSize: 14,
              onTap: widget.data.onAddSlide,
            ),
            const SizedBox(width: 4),
            GhostIconButton(
              icon: Icons.keyboard_double_arrow_left_rounded,
              tooltip: 'Hide panel',
              size: 22,
              iconSize: 14,
              onTap: widget.onCollapse,
            ),
          ],
        ),
        Expanded(
          child: ReorderableListView.builder(
            primary: false,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
            shrinkWrap: true,
            physics: const AlwaysScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: widget.data.slides.length,
            proxyDecorator: (child, index, animation) => Transform.scale(
              scale: 1.02 + 0.02 * animation.value,
              child: child,
            ),
            onReorder: (oldIndex, newIndex) {
              final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
              widget.data.onMoveSlide(oldIndex, target);
            },
            itemBuilder: (context, index) {
              final slide = widget.data.slides[index];
              return ReorderableDragStartListener(
                key: ValueKey('slide-${slide.id}'),
                index: index,
                child: _SlideThumb(
                  slide: slide,
                  index: index,
                  selected: slide == widget.data.currentSlide,
                  onTap: () => widget.data.onSelectSlide(index),
                  onContextMenu: (position) =>
                      _slideMenu(context, position, index),
                ),
              );
            },
          ),
        ),

        const Hairline(),

        // ---------------------------------------------------------- layers
        SectionHeader(
          'Layers',
          trailing: [
            GhostIconButton(
              icon: _layersExpanded
                  ? Icons.keyboard_arrow_down_rounded
                  : Icons.keyboard_arrow_right_rounded,
              tooltip: _layersExpanded ? 'Collapse layers' : 'Expand layers',
              size: 22,
              iconSize: 14,
              onTap: () =>
                  setState(() => _layersExpanded = !_layersExpanded),
            ),
            const SizedBox(width: 4),
          ],
        ),
        if (_layersExpanded)
          Expanded(
            flex: 2,
            child: widget.data.elements.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: Text(
                      'Nothing on this slide yet',
                      textAlign: TextAlign.center,
                      style: Ds.tiny.copyWith(color: Ds.textTertiary),
                    ),
                  )
                : ReorderableListView.builder(
                    primary: false,
                    shrinkWrap: true,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    buildDefaultDragHandles: false,
                    itemCount: widget.data.elements.length,
                    proxyDecorator: (child, index, animation) =>
                        Transform.scale(
                      scale: 1.01 + 0.01 * animation.value,
                      child: child,
                    ),
                    onReorder: (oldDisplay, newDisplay) {
                      final n = widget.data.elements.length;
                      final target =
                          newDisplay > oldDisplay ? newDisplay - 1 : newDisplay;
                      // Display order is topmost-first; model is bottom-first.
                      widget.data.onReorderElements(
                        (n - 1 - oldDisplay).clamp(0, n - 1),
                        (n - 1 - target).clamp(0, n - 1),
                      );
                    },
                    itemBuilder: (context, displayIndex) {
                      final element =
                          widget.data.elements.reversed.toList()[displayIndex];
                      return ReorderableDragStartListener(
                        key: ValueKey('layer-${element.id}'),
                        index: displayIndex,
                        child: _LayerRow(
                          label: autoLabel(element),
                          typeIcon: iconFor(element),
                          selected: widget.data.selectedIds.contains(element.id),
                          onTap: () =>
                              widget.data.onSelectElement(element.id),
                          onRename: (name) =>
                              widget.data.onRenameElement(element.id, name),
                          onDuplicate: () =>
                              widget.data.onDuplicateElement(element.id),
                          onDelete: () =>
                              widget.data.onDeleteElement(element.id),
                        ),
                      );
                    },
                  ),
          ),
        if (!_layersExpanded) const Spacer(),
      ],
    );
  }

  Future<void> _slideMenu(
      BuildContext context, Offset position, int index) async {
    final choice = await showDsMenu<String>(
      context: context,
      position: position,
      entries: [
        MenuEntry('duplicate', 'Duplicate', icon: Icons.copy_rounded),
        const MenuBreak(),
        MenuEntry('delete', 'Delete slide',
            icon: Icons.delete_outline_rounded, danger: true),
      ],
    );
    switch (choice) {
      case 'duplicate':
        widget.data.onDuplicateSlide(index);
      case 'delete':
        widget.data.onDeleteSlide(index);
    }
  }
}

// --------------------------------------------------------------------- thumb

class _SlideThumb extends StatefulWidget {
  final Slide slide;
  final int index;
  final bool selected;
  final VoidCallback onTap;
  final void Function(Offset) onContextMenu;

  const _SlideThumb({
    required this.slide,
    required this.index,
    required this.selected,
    required this.onTap,
    required this.onContextMenu,
  });

  @override
  State<_SlideThumb> createState() => _SlideThumbState();
}

class _SlideThumbState extends State<_SlideThumb> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final borderColor = widget.selected
        ? Ds.accent
        : _hover
            ? Colors.white24
            : Ds.hairline;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 14,
            child: Text(
              '${widget.index + 1}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: Ds.family,
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                color: widget.selected ? Ds.accent : Ds.textTertiary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => setState(() => _hover = true),
              onExit: (_) => setState(() => _hover = false),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap,
                onSecondaryTapUp: (d) => widget.onContextMenu(d.globalPosition),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(Ds.rSm),
                      border: Border.all(color: borderColor, width: 1.5),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(Ds.rSm - 1),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(
                              color: parseHexColor(
                                  widget.slide.backgroundColorHex)),
                          if (widget.slide.thumbnailBytes != null)
                            Image.memory(widget.slide.thumbnailBytes!,
                                fit: BoxFit.cover),
                          if (_hover && !widget.selected)
                            ColoredBox(color: Colors.white.withValues(alpha: 0.06)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------- layers

String autoLabel(Element e) {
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

IconData iconFor(Element e) {
  switch (e.type) {
    case ElementType.text:
      return Icons.text_fields_rounded;
    case ElementType.image:
      return Icons.image_outlined;
    case ElementType.pen:
      return Icons.gesture;
    case ElementType.group:
      return Icons.workspaces_outline;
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
          return Icons.star_border_rounded;
        case 'line':
          return Icons.horizontal_rule;
        case 'arrow':
          return Icons.arrow_forward_rounded;
        default:
          return Icons.crop_square_rounded;
      }
    case ElementType.table:
      return Icons.table_chart_outlined;
    case ElementType.chart:
      return Icons.bar_chart_rounded;
    case ElementType.smartArt:
      return Icons.account_tree_outlined;
  }
}

class _LayerRow extends StatefulWidget {
  final String label;
  final IconData typeIcon;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<String> onRename;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  const _LayerRow({
    required this.label,
    required this.typeIcon,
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
  bool _hover = false;
  bool _editing = false;
  late final TextEditingController _controller = TextEditingController();
  late final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _beginEdit() {
    setState(() {
      _editing = true;
      _controller.text = widget.label;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focus.requestFocus();
      _controller.selection =
          TextSelection(baseOffset: 0, extentOffset: _controller.text.length);
    });
  }

  void _commit() {
    final value = _controller.text.trim();
    setState(() => _editing = false);
    _focus.unfocus();
    if (value.isNotEmpty && value != widget.label) widget.onRename(value);
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _editing ? null : widget.onTap,
        onDoubleTap: _beginEdit,
        onSecondaryTapUp: (d) async {
          final choice = await showDsMenu<String>(
            context: context,
            position: d.globalPosition,
            entries: [
              MenuEntry('rename', 'Rename',
                  icon: Icons.edit_outlined, enabled: !_editing),
              MenuEntry('duplicate', 'Duplicate', icon: Icons.copy_rounded),
              const MenuBreak(),
              MenuEntry('delete', 'Delete',
                  icon: Icons.delete_outline_rounded, danger: true),
            ],
          );
          switch (choice) {
            case 'rename':
              _beginEdit();
            case 'duplicate':
              widget.onDuplicate();
            case 'delete':
              widget.onDelete();
          }
        },
        child: Container(
          height: 30,
          margin: const EdgeInsets.symmetric(vertical: 1),
          padding: const EdgeInsets.symmetric(horizontal: 7),
          decoration: BoxDecoration(
            color: widget.selected
                ? Ds.accentSoft
                : _hover
                    ? Ds.hover
                    : null,
            borderRadius: BorderRadius.circular(Ds.rSm),
          ),
          child: Row(
            children: [
              Icon(
                widget.typeIcon,
                size: 13,
                color: widget.selected ? Ds.accent : Ds.textTertiary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _editing
                    ? TextField(
                        controller: _controller,
                        focusNode: _focus,
                        style: Ds.value,
                        decoration: const InputDecoration(
                            isCollapsed: true,
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(vertical: 8)),
                        onSubmitted: (_) => _commit(),
                      )
                    : Text(
                        widget.label,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: Ds.family,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: widget.selected
                              ? Ds.textPrimary
                              : Ds.textSecondary,
                        ),
                      ),
              ),
              if (_hover && !_editing) ...[
                GhostIconButton(
                  icon: Icons.edit_outlined,
                  size: 22,
                  iconSize: 12,
                  tooltip: 'Rename',
                  onTap: _beginEdit,
                ),
                GhostIconButton(
                  icon: Icons.copy_rounded,
                  size: 22,
                  iconSize: 12,
                  tooltip: 'Duplicate',
                  onTap: widget.onDuplicate,
                ),
                GhostIconButton(
                  icon: Icons.delete_outline_rounded,
                  size: 22,
                  iconSize: 12,
                  tooltip: 'Delete',
                  danger: true,
                  onTap: widget.onDelete,
                ),
              ] else if (widget.selected)
                const SizedBox(width: 66),
            ],
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- collapsed

/// Rail shown when the whole sidebar collapses to a 44px strip.
class LeftSidebarRail extends StatelessWidget {
  final VoidCallback onExpand;

  const LeftSidebarRail({super.key, required this.onExpand});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 10),
        GhostIconButton(
          icon: Icons.slideshow_outlined,
          tooltip: 'Show slides & layers',
          active: true,
          onTap: onExpand,
        ),
      ],
    );
  }
}
