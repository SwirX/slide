import 'package:flutter/material.dart' hide Element;
import 'package:slide/document/models/slide.dart';
import 'package:slide/ui/components/sidebar/layer_tile.dart';
import 'package:slide/ui/components/sidebar/sidebar_data.dart';
import 'package:slide/ui/components/sidebar/slide_card.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/theme/design_v2.dart';

/// The open left sidebar: a slides strip over a layers list.
///
/// Two collapsible sections rather than a fixed split, because a deck-heavy
/// project wants all slides while a busy slide wants all layers, and a user
/// should be able to give either one the room. Each section scrolls
/// independently so one long list never buries the other's header.
class LeftSidebar extends StatefulWidget {
  const LeftSidebar({
    super.key,
    required this.data,
    required this.onCollapse,
  });

  final SidebarData data;
  final VoidCallback onCollapse;

  @override
  State<LeftSidebar> createState() => _LeftSidebarState();
}

class _LeftSidebarState extends State<LeftSidebar> {
  bool _slidesExpanded = true;
  bool _layersExpanded = true;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    // When both are open, layers get the larger share: on a busy slide that is
    // the list being actively worked, and slides stay a compact filmstrip.
    final bothOpen = _slidesExpanded && _layersExpanded;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SidebarHeader(onCollapse: widget.onCollapse),
        const Hairline(),
        _Section(
          title: 'Slides',
          count: data.slides.length,
          expanded: _slidesExpanded,
          onToggle: () => setState(() => _slidesExpanded = !_slidesExpanded),
          trailing: GhostIconButton(
            icon: Icons.add_rounded,
            tooltip: 'Add slide',
            size: 24,
            iconSize: 15,
            onTap: data.onAddSlide,
          ),
        ),
        if (_slidesExpanded)
          Expanded(
            flex: bothOpen ? 3 : 1,
            child: _SlideStrip(data: data),
          ),
        const Hairline(),
        _Section(
          title: 'Layers',
          count: data.elements.length,
          expanded: _layersExpanded,
          onToggle: () => setState(() => _layersExpanded = !_layersExpanded),
        ),
        if (_layersExpanded)
          Expanded(
            flex: bothOpen ? 4 : 1,
            child: _LayerList(data: data),
          ),
        if (!_slidesExpanded && !_layersExpanded) const Spacer(),
      ],
    );
  }
}

class _SidebarHeader extends StatelessWidget {
  const _SidebarHeader({required this.onCollapse});

  final VoidCallback onCollapse;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
      child: Row(
        children: [
          const Icon(Icons.layers_outlined, size: 15, color: Ds.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Deck',
              style: Ds2.rowLabel.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          GhostIconButton(
            icon: Icons.keyboard_double_arrow_left_rounded,
            tooltip: 'Collapse panel',
            size: 24,
            iconSize: 15,
            onTap: onCollapse,
          ),
        ],
      ),
    );
  }
}

/// A collapsible section header with a count chip.
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.count,
    required this.expanded,
    required this.onToggle,
    this.trailing,
  });

  final String title;
  final int count;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return StatefulSurface(
      onTap: onToggle,
      borderRadius: BorderRadius.zero,
      pressScale: 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
        child: Row(
          children: [
            AnimatedRotation(
              turns: expanded ? 0 : -0.25,
              duration: Motion.hover,
              child: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: Ds.textTertiary,
              ),
            ),
            const SizedBox(width: 4),
            Text(title.toUpperCase(), style: Ds.label),
            const SizedBox(width: 6),
            _CountChip(count: count),
            const Spacer(),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: Ds.raised,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        '$count',
        style: Ds2.monoValue.copyWith(fontSize: 9.5, color: Ds.textTertiary),
      ),
    );
  }
}

class _SlideStrip extends StatelessWidget {
  const _SlideStrip({required this.data});

  final SidebarData data;

  @override
  Widget build(BuildContext context) {
    if (data.slides.isEmpty) {
      return const _EmptyHint(
        icon: Icons.slideshow_outlined,
        message: 'No slides yet',
      );
    }

    return ReorderableListView.builder(
      primary: false,
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
      buildDefaultDragHandles: false,
      itemCount: data.slides.length,
      proxyDecorator: (child, index, animation) => AnimatedBuilder(
        animation: animation,
        builder: (context, _) => Transform.scale(
          scale: 1.02 + 0.02 * Curves.easeOut.transform(animation.value),
          child: child,
        ),
      ),
      onReorder: (oldIndex, newIndex) {
        final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
        data.onMoveSlide(oldIndex, target);
      },
      itemBuilder: (context, index) {
        final Slide slide = data.slides[index];
        return ReorderableDragStartListener(
          key: ValueKey('slide-${slide.id}'),
          index: index,
          child: SlideCard(
            slide: slide,
            index: index,
            selected: slide.id == data.currentSlide?.id,
            onTap: () => data.onSelectSlide(index),
            onContextMenu: (position) =>
                _showSlideMenu(context, position, index, data),
          ),
        );
      },
    );
  }
}

Future<void> _showSlideMenu(
  BuildContext context,
  Offset position,
  int index,
  SidebarData data,
) async {
  final choice = await showDsMenu<String>(
    context: context,
    position: position,
    entries: [
      const MenuEntry('duplicate', 'Duplicate', icon: Icons.copy_rounded),
      const MenuBreak(),
      const MenuEntry(
        'delete',
        'Delete slide',
        icon: Icons.delete_outline_rounded,
        danger: true,
      ),
    ],
  );
  switch (choice) {
    case 'duplicate':
      data.onDuplicateSlide(index);
    case 'delete':
      data.onDeleteSlide(index);
  }
}

class _LayerList extends StatelessWidget {
  const _LayerList({required this.data});

  final SidebarData data;

  @override
  Widget build(BuildContext context) {
    if (data.elements.isEmpty) {
      return const _EmptyHint(
        icon: Icons.category_outlined,
        message: 'Nothing on this slide yet',
      );
    }

    // Display is topmost-first; the model stores bottom-first, so both the
    // list and the reorder indices are mirrored.
    final displayed = data.elements.reversed.toList();
    final count = displayed.length;

    return ReorderableListView.builder(
      primary: false,
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
      buildDefaultDragHandles: false,
      itemCount: count,
      proxyDecorator: (child, index, animation) => AnimatedBuilder(
        animation: animation,
        builder: (context, _) => Material(
          color: Colors.transparent,
          child: Transform.scale(
            scale: 1.01 + 0.02 * Curves.easeOut.transform(animation.value),
            child: child,
          ),
        ),
      ),
      onReorder: (oldDisplay, newDisplay) {
        final target = newDisplay > oldDisplay ? newDisplay - 1 : newDisplay;
        data.onReorderElements(
          (count - 1 - oldDisplay).clamp(0, count - 1),
          (count - 1 - target).clamp(0, count - 1),
        );
      },
      itemBuilder: (context, index) {
        final element = displayed[index];
        return ReorderableDragStartListener(
          key: ValueKey('layer-${element.id}'),
          index: index,
          child: LayerTile(
            element: element,
            selected: data.selectedIds.contains(element.id),
            hidden: data.hiddenElementIds.contains(element.id),
            locked: data.lockedElementIds.contains(element.id),
            onTap: () => data.onSelectElement(element.id),
            onRename: (name) => data.onRenameElement(element.id, name),
            onDuplicate: () => data.onDuplicateElement(element.id),
            onDelete: () => data.onDeleteElement(element.id),
            onToggleVisibility: data.onToggleElementVisibility == null
                ? null
                : () => data.onToggleElementVisibility!(element.id),
            onToggleLock: data.onToggleElementLock == null
                ? null
                : () => data.onToggleElementLock!(element.id),
          ),
        );
      },
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22, color: Ds.textTertiary.withValues(alpha: 0.5)),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Ds2.rowHint,
          ),
        ],
      ),
    );
  }
}

/// The collapsed rail: a thin strip of icon buttons.
///
/// Wide enough for a comfortable target, and each button expands the panel to
/// the section it represents rather than just reopening the last state, so the
/// rail doubles as navigation.
class LeftSidebarRail extends StatelessWidget {
  const LeftSidebarRail({
    super.key,
    required this.onExpand,
    required this.slideCount,
    required this.layerCount,
  });

  final VoidCallback onExpand;
  final int slideCount;
  final int layerCount;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 8),
        GhostIconButton(
          icon: Icons.keyboard_double_arrow_right_rounded,
          tooltip: 'Expand panel',
          size: 28,
          iconSize: 15,
          onTap: onExpand,
        ),
        const SizedBox(height: 6),
        const Hairline(),
        const SizedBox(height: 10),
        _RailButton(
          icon: Icons.slideshow_outlined,
          label: '$slideCount',
          tooltip: '$slideCount slides',
          onTap: onExpand,
        ),
        const SizedBox(height: 8),
        _RailButton(
          icon: Icons.layers_outlined,
          label: '$layerCount',
          tooltip: '$layerCount layers on this slide',
          onTap: onExpand,
        ),
      ],
    );
  }
}

/// An icon over a count, for the collapsed rail.
class _RailButton extends StatelessWidget {
  const _RailButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: StatefulSurface(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Ds.rMd),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: Ds.textSecondary),
            const SizedBox(height: 2),
            Text(
              label,
              style: Ds2.monoValue.copyWith(fontSize: 9.5),
            ),
          ],
        ),
      ),
    );
  }
}
