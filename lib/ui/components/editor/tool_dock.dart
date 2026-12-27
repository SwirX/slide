import 'package:flutter/material.dart';
import 'package:slide/ui/controllers/canvas_tool.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/theme/design_v2.dart';

/// One entry in the tool dock: a primary tool plus optional variants that
/// share a slot.
class ToolSlot {
  const ToolSlot({
    required this.primary,
    required this.icon,
    required this.label,
    required this.shortcut,
    this.variants = const [],
  });

  final CanvasTool primary;
  final IconData icon;
  final String label;
  final String shortcut;

  /// Alternate tools reachable from this slot's flyout, e.g. the shape family.
  final List<ToolVariant> variants;

  bool get hasVariants => variants.isNotEmpty;

  /// Whether [tool] belongs to this slot, so the slot highlights when any of
  /// its variants is active.
  bool owns(CanvasTool tool) =>
      tool == primary || variants.any((variant) => variant.tool == tool);
}

class ToolVariant {
  const ToolVariant({
    required this.tool,
    required this.icon,
    required this.label,
    required this.shortcut,
  });

  final CanvasTool tool;
  final IconData icon;
  final String label;
  final String shortcut;
}

/// Vertical tool dock floating on the canvas's left edge.
///
/// A dock rather than a strip in the top bar because the tools are the most
/// frequent action on the canvas, and putting them beside the canvas keeps the
/// pointer's travel short. Shape variants live in a flyout so the dock stays
/// one column wide.
class ToolDock extends StatelessWidget {
  const ToolDock({
    super.key,
    required this.activeTool,
    required this.onSelect,
  });

  final CanvasTool activeTool;
  final ValueChanged<CanvasTool> onSelect;

  static const List<ToolSlot> slots = [
    ToolSlot(
      primary: CanvasTool.select,
      icon: Icons.near_me_rounded,
      label: 'Select',
      shortcut: 'V',
    ),
    ToolSlot(
      primary: CanvasTool.text,
      icon: Icons.title_rounded,
      label: 'Text',
      shortcut: 'T',
    ),
    ToolSlot(
      primary: CanvasTool.image,
      icon: Icons.image_outlined,
      label: 'Image',
      shortcut: 'I',
    ),
    ToolSlot(
      primary: CanvasTool.pen,
      icon: Icons.gesture_rounded,
      label: 'Pen',
      shortcut: 'P',
    ),
    ToolSlot(
      primary: CanvasTool.rectangle,
      icon: Icons.crop_square_rounded,
      label: 'Shape',
      shortcut: 'R',
      variants: [
        ToolVariant(
          tool: CanvasTool.rectangle,
          icon: Icons.crop_square_rounded,
          label: 'Rectangle',
          shortcut: 'R',
        ),
        ToolVariant(
          tool: CanvasTool.circle,
          icon: Icons.circle_outlined,
          label: 'Ellipse',
          shortcut: 'O',
        ),
        ToolVariant(
          tool: CanvasTool.triangle,
          icon: Icons.change_history_outlined,
          label: 'Triangle',
          shortcut: 'Y',
        ),
        ToolVariant(
          tool: CanvasTool.star,
          icon: Icons.star_border_rounded,
          label: 'Star',
          shortcut: 'W',
        ),
        ToolVariant(
          tool: CanvasTool.line,
          icon: Icons.horizontal_rule_rounded,
          label: 'Line',
          shortcut: 'L',
        ),
        ToolVariant(
          tool: CanvasTool.arrow,
          icon: Icons.arrow_forward_rounded,
          label: 'Arrow',
          shortcut: 'A',
        ),
      ],
    ),
  ToolSlot(
      primary: CanvasTool.chart,
      icon: Icons.bar_chart_rounded,
      label: 'Chart',
      shortcut: 'C',
    ),
    ToolSlot(
      primary: CanvasTool.table,
      icon: Icons.table_chart_outlined,
      label: 'Table',
      shortcut: 'B',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Ds.panel,
        borderRadius: BorderRadius.circular(Ds.rLg + 4),
        border: Border.all(color: Ds.hairline),
        boxShadow: const [
          BoxShadow(color: Color(0x40000000), blurRadius: 16, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final slot in slots)
            _ToolButton(
              slot: slot,
              active: slot.owns(activeTool),
              activeTool: activeTool,
              onSelect: onSelect,
            ),
        ],
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.slot,
    required this.active,
    required this.activeTool,
    required this.onSelect,
  });

  final ToolSlot slot;
  final bool active;
  final CanvasTool activeTool;
  final ValueChanged<CanvasTool> onSelect;

  /// The icon shown: the active variant's when one of this slot's variants is
  /// selected, otherwise the slot's default. So picking Ellipse leaves the dock
  /// showing the ellipse glyph, not the rectangle.
  IconData get _shownIcon {
    if (!slot.hasVariants) return slot.icon;
    for (final variant in slot.variants) {
      if (variant.tool == activeTool) return variant.icon;
    }
    return slot.icon;
  }

  Future<void> _openFlyout(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final origin = box.localToGlobal(box.size.centerRight(Offset.zero));

    final picked = await showDsMenu<String>(
      context: context,
      position: origin.translate(6, -10),
      width: 168,
      entries: [
        for (final variant in slot.variants)
          MenuEntry(
            variant.tool.name,
            variant.label,
            icon: variant.icon,
            shortcut: variant.shortcut,
          ),
      ],
    );
    if (picked == null) return;
    final tool = CanvasTool.values.firstWhere((t) => t.name == picked);
    onSelect(tool);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Tooltip(
        message: '${slot.label}  ${slot.shortcut}',
        waitDuration: const Duration(milliseconds: 400),
        child: StatefulSurface(
          onTap: () => onSelect(slot.primary),
          selected: active,
          semanticLabel: slot.label,
          borderRadius: BorderRadius.circular(Ds.rMd + 1),
          padding: const EdgeInsets.all(7),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                _shownIcon,
                size: 18,
                color: active ? Ds.accent : Ds.textSecondary,
              ),
              if (slot.hasVariants)
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _openFlyout(context),
                    child: Icon(
                      Icons.arrow_drop_down_rounded,
                      size: 12,
                      color: active ? Ds.accent : Ds.textTertiary,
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
