import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:slide/ui/theme/design.dart';

/// Motion durations and curves shared by every rebuilt surface.
///
/// Centralised so hover, press and reveal timings stay identical across the
/// app. The values are deliberately short: this is a tool, and a 300ms hover
/// wash reads as lag when the pointer is moving between many controls.
abstract final class Motion {
  static const Duration hover = Duration(milliseconds: 110);
  static const Duration press = Duration(milliseconds: 70);
  static const Duration reveal = Duration(milliseconds: 180);
  static const Duration sectionSwap = Duration(milliseconds: 220);

  static const Curve out = Curves.easeOutCubic;
  static const Curve inOut = Curves.easeInOutCubic;

  /// Curve for a surface entering: slight overshoot, no bounce.
  static const Curve enter = Curves.easeOutQuart;
}

/// Additional surface and state tokens the rebuilt settings shell needs.
///
/// Kept beside [Ds] rather than inside it so the existing editor chrome is
/// untouched, and so this layer can be reviewed as one diff.
abstract final class Ds2 {
  /// Recessed well behind grouped content, one step darker than [Ds.bg].
  static const Color sunken = Color(0xFF181818);

  /// Frosted overlay tint used behind blurred sheets.
  static const Color scrim = Color(0x99101014);

  /// Border on a focused control. Meets 3:1 against both [Ds.panel] and
  /// [Ds.raised], which WCAG 2.2 requires for a non-text focus indicator.
  static const Color focusRing = Color(0xFF7FB4FF);

  /// Success and warning, for validation copy rather than decoration.
  static const Color positive = Color(0xFF3FCF8E);
  static const Color caution = Color(0xFFE5A83C);

  /// Row heights. 32 keeps a comfortable 8px rhythm around a 16px control and
  /// clears the 24px minimum target WCAG 2.2 asks for on pointer input.
  static const double rowHeight = 32;
  static const double railWidth = 208;

  static const double gutter = 20;
  static const double sectionGap = 28;

  /// Longest measure for body copy. Past roughly 75 characters the eye loses
  /// the line start on the return sweep.
  static const double proseMaxWidth = 560;

  static const TextStyle displayTitle = TextStyle(
    fontFamily: Ds.family,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.2,
    color: Ds.textPrimary,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontFamily: Ds.family,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 1.3,
    color: Ds.textPrimary,
  );

  static const TextStyle rowLabel = TextStyle(
    fontFamily: Ds.family,
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    height: 1.35,
    color: Ds.textPrimary,
  );

  static const TextStyle rowHint = TextStyle(
    fontFamily: Ds.family,
    fontSize: 11,
    fontWeight: FontWeight.w400,
    height: 1.45,
    color: Ds.textTertiary,
  );

  static const TextStyle monoValue = TextStyle(
    fontFamily: Ds.family,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.4,
    fontFeatures: [FontFeature.tabularFigures()],
    color: Ds.textSecondary,
  );
}

/// A focusable, hoverable, pressable surface with the full state contract.
///
/// Built once here because every control in the rebuilt shell needs the same
/// nine states, and hand-rolling them per widget is how inconsistencies and
/// missing focus rings appear. Keyboard activation is wired to both Enter and
/// Space, which screen-reader users and keyboard-only users both expect.
class StatefulSurface extends StatefulWidget {
  const StatefulSurface({
    super.key,
    required this.child,
    this.onTap,
    this.selected = false,
    this.semanticLabel,
    this.tooltip,
    this.borderRadius,
    this.padding,
    this.baseColor,
    this.hoverColor,
    this.selectedColor,
    this.cursor = SystemMouseCursors.click,
    this.autofocus = false,
    this.pressScale = 0.985,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final String? semanticLabel;
  final String? tooltip;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? baseColor;
  final Color? hoverColor;
  final Color? selectedColor;
  final MouseCursor cursor;
  final bool autofocus;

  /// A press shrink this subtle is felt rather than seen, which is what keeps a
  /// dense tool from feeling toy-like.
  final double pressScale;

  @override
  State<StatefulSurface> createState() => _StatefulSurfaceState();
}

class _StatefulSurfaceState extends State<StatefulSurface> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _enabled => widget.onTap != null;

  void _handleFocusChange(bool focused) {
    if (_focused == focused) return;
    setState(() => _focused = focused);
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (!_enabled) return KeyEventResult.ignored;
    final isActivator = event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter ||
        event.logicalKey == LogicalKeyboardKey.space;
    if (!isActivator) return KeyEventResult.ignored;

    if (event is KeyDownEvent) {
      setState(() => _pressed = true);
      return KeyEventResult.handled;
    }
    if (event is KeyUpEvent) {
      setState(() => _pressed = false);
      widget.onTap!.call();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ?? BorderRadius.circular(Ds.rMd);

    final Color? background;
    if (widget.selected) {
      background = widget.selectedColor ?? Ds.accentSoft;
    } else if (!_enabled) {
      background = null;
    } else if (_pressed) {
      background = Ds.active;
    } else if (_hovered) {
      background = widget.hoverColor ?? Ds.hover;
    } else {
      background = widget.baseColor;
    }

    Widget surface = AnimatedScale(
      scale: _pressed && _enabled ? widget.pressScale : 1,
      duration: Motion.press,
      curve: Motion.out,
      child: AnimatedContainer(
        duration: Motion.hover,
        curve: Motion.out,
        padding: widget.padding,
        decoration: BoxDecoration(
          color: background,
          borderRadius: radius,
          border: Border.all(
            color: _focused && _enabled ? Ds2.focusRing : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: widget.child,
      ),
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      surface = Tooltip(message: widget.tooltip!, child: surface);
    }

    return Semantics(
      label: widget.semanticLabel,
      button: _enabled,
      selected: widget.selected,
      enabled: _enabled,
      child: Focus(
        autofocus: widget.autofocus,
        canRequestFocus: _enabled,
        onFocusChange: _handleFocusChange,
        onKeyEvent: _handleKey,
        child: MouseRegion(
          cursor: _enabled ? widget.cursor : SystemMouseCursors.basic,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() {
            _hovered = false;
            _pressed = false;
          }),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
            onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
            onTapCancel:
                _enabled ? () => setState(() => _pressed = false) : null,
            onTap: widget.onTap,
            child: surface,
          ),
        ),
      ),
    );
  }
}

/// Grouped content with a heading, on a panel one step above the page.
///
/// Proximity does the grouping: 8px inside a group, 20px between groups, so
/// related rows read as one block without needing a divider between each.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.trailing,
    this.icon,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget? trailing;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Ds.panel,
        borderRadius: BorderRadius.circular(Ds.rLg + 2),
        border: Border.all(color: Ds.hairline),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: Ds.textTertiary),
                const SizedBox(width: 9),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Ds2.sectionTitle),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(subtitle!, style: Ds2.rowHint),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                trailing!,
              ],
            ],
          ),
          const SizedBox(height: 14),
          for (var index = 0; index < children.length; index++) ...[
            if (index > 0) const SizedBox(height: 8),
            children[index],
          ],
        ],
      ),
    );
  }
}

/// One label-plus-control row.
///
/// The label column is flexible rather than fixed so a long hint wraps instead
/// of pushing the control off the panel, which is what a fixed width does at
/// narrow widths.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.label,
    required this.control,
    this.hint,
    this.error,
    this.controlWidth = 190,
  });

  final String label;
  final String? hint;

  /// Validation copy. Rendered as text, not colour alone, so the failure is
  /// perceivable without colour vision.
  final String? error;

  final Widget control;
  final double controlWidth;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Ds2.rowLabel),
                if (hint != null) ...[
                  const SizedBox(height: 3),
                  Text(hint!, style: Ds2.rowHint),
                ],
                if (error != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          size: 12, color: Ds.danger),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          error!,
                          style: Ds2.rowHint.copyWith(color: Ds.danger),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 20),
        SizedBox(width: controlWidth, child: control),
      ],
    );
  }
}

/// Segmented control for a small set of mutually exclusive choices.
///
/// Preferred over a dropdown when the options are few and comparing them
/// matters, because it shows every option without a click.
class SegmentedChoice<T> extends StatelessWidget {
  const SegmentedChoice({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.semanticGroupLabel,
  });

  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;
  final String? semanticGroupLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticGroupLabel,
      container: true,
      child: Container(
        height: 28,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: Ds2.sunken,
          borderRadius: BorderRadius.circular(Ds.rMd + 1),
          border: Border.all(color: Ds.hairline),
        ),
        child: Row(
          children: [
            for (final option in options)
              Expanded(
                child: StatefulSurface(
                  onTap: () => onChanged(option.$1),
                  selected: option.$1 == value,
                  semanticLabel: option.$2,
                  selectedColor: Ds.raised,
                  borderRadius: BorderRadius.circular(Ds.rMd - 1),
                  pressScale: 1,
                  child: Center(
                    child: Text(
                      option.$2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: Ds.family,
                        fontSize: 11.5,
                        fontWeight: option.$1 == value
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: option.$1 == value
                            ? Ds.textPrimary
                            : Ds.textTertiary,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A labelled slider whose current value is always visible.
///
/// The readout uses tabular figures so the number does not shift horizontally
/// while dragging, which is otherwise the most distracting part of a slider.
class LabeledSlider extends StatelessWidget {
  const LabeledSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.formatter,
    this.semanticLabel,
  });

  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final String Function(double) formatter;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      slider: true,
      value: formatter(value),
      child: Row(
        children: [
          Expanded(
            child: MiniSlider(
              value: value,
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 54,
            child: Text(
              formatter(value),
              textAlign: TextAlign.right,
              style: Ds2.monoValue,
            ),
          ),
        ],
      ),
    );
  }
}

/// Left navigation rail with keyboard support.
///
/// Up and Down move between sections, so the whole page is reachable without a
/// pointer. Home and End jump to the ends, which is what a listbox is expected
/// to do.
class NavigationRail2 extends StatelessWidget {
  const NavigationRail2({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.header,
    this.footer,
  });

  final List<({IconData icon, String label, String? badge})> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Widget? header;
  final Widget? footer;

  void _move(int delta) {
    if (items.isEmpty) return;
    final next = (selectedIndex + delta).clamp(0, items.length - 1);
    if (next != selectedIndex) onSelected(next);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: Ds2.railWidth,
      decoration: const BoxDecoration(
        color: Ds2.sunken,
        border: Border(right: BorderSide(color: Ds.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?header,
          Expanded(
            child: Focus(
              onKeyEvent: (node, event) {
                if (event is! KeyDownEvent) return KeyEventResult.ignored;
                switch (event.logicalKey) {
                  case LogicalKeyboardKey.arrowDown:
                    _move(1);
                    return KeyEventResult.handled;
                  case LogicalKeyboardKey.arrowUp:
                    _move(-1);
                    return KeyEventResult.handled;
                  case LogicalKeyboardKey.home:
                    onSelected(0);
                    return KeyEventResult.handled;
                  case LogicalKeyboardKey.end:
                    onSelected(items.length - 1);
                    return KeyEventResult.handled;
                  default:
                    return KeyEventResult.ignored;
                }
              },
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                itemCount: items.length,
                itemExtent: Ds2.rowHeight + 4,
                itemBuilder: (context, index) {
                  final item = items[index];
                  final selected = index == selectedIndex;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: StatefulSurface(
                      onTap: () => onSelected(index),
                      selected: selected,
                      semanticLabel: item.label,
                      borderRadius: BorderRadius.circular(Ds.rMd + 1),
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      child: Row(
                        children: [
                          Icon(
                            item.icon,
                            size: 15,
                            color: selected ? Ds.accent : Ds.textTertiary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.label,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: Ds.family,
                                fontSize: 12.5,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: selected
                                    ? Ds.textPrimary
                                    : Ds.textSecondary,
                              ),
                            ),
                          ),
                          if (item.badge != null)
                            _Badge(text: item.badge!),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          ?footer,
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Ds.accentSoft,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: Ds.family,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          color: Ds.accent,
        ),
      ),
    );
  }
}

/// Search input that filters a list live.
class FilterField extends StatefulWidget {
  const FilterField({
    super.key,
    required this.onChanged,
    this.hint = 'Search',
    this.autofocus = false,
  });

  final ValueChanged<String> onChanged;
  final String hint;
  final bool autofocus;

  @override
  State<FilterField> createState() => _FilterFieldState();
}

class _FilterFieldState extends State<FilterField> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (_focused == _focusNode.hasFocus) return;
      setState(() => _focused = _focusNode.hasFocus);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    widget.onChanged('');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final hasText = _controller.text.isNotEmpty;
    return AnimatedContainer(
      duration: Motion.hover,
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: Ds.raised,
        borderRadius: BorderRadius.circular(Ds.rMd + 1),
        border: Border.all(
          color: _focused ? Ds2.focusRing : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, size: 14, color: Ds.textTertiary),
          const SizedBox(width: 7),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              autofocus: widget.autofocus,
              style: Ds.value,
              cursorWidth: 1.5,
              cursorColor: Ds.accent,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: widget.hint,
                hintStyle: Ds2.rowHint.copyWith(fontSize: 12),
              ),
              onChanged: (value) {
                widget.onChanged(value);
                setState(() {});
              },
            ),
          ),
          if (hasText)
            GhostIconButton(
              icon: Icons.close_rounded,
              size: 20,
              iconSize: 13,
              tooltip: 'Clear',
              onTap: _clear,
            ),
        ],
      ),
    );
  }
}

/// Destructive-action block, visually separated from ordinary settings.
///
/// Set apart by a danger-tinted border rather than by colour on the label
/// alone, and every action states its consequence in text.
class DangerZone extends StatelessWidget {
  const DangerZone({super.key, required this.actions});

  final List<({String label, String consequence, VoidCallback onConfirm})>
      actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Ds.danger.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(Ds.rLg + 2),
        border: Border.all(color: Ds.danger.withValues(alpha: 0.28)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  size: 15, color: Ds.danger),
              const SizedBox(width: 9),
              Text(
                'Irreversible actions',
                style: Ds2.sectionTitle.copyWith(color: Ds.danger),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var index = 0; index < actions.length; index++) ...[
            if (index > 0) const SizedBox(height: 10),
            SettingsRow(
              label: actions[index].label,
              hint: actions[index].consequence,
              controlWidth: 128,
              control: FlatActionButton(
                label: 'Run',
                icon: Icons.delete_outline_rounded,
                danger: true,
                onTap: actions[index].onConfirm,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Confirmation sheet for a destructive action.
///
/// The confirm button is the danger colour and the cancel is the quiet default,
/// so the safe choice is the one the eye lands on first.
Future<bool> confirmDestructive(
  BuildContext context, {
  required String title,
  required String body,
  String confirmLabel = 'Delete',
}) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierColor: Ds2.scrim,
    barrierDismissible: true,
    barrierLabel: 'Dismiss',
    transitionDuration: Motion.reveal,
    transitionBuilder: (context, animation, secondary, child) {
      final eased = CurvedAnimation(parent: animation, curve: Motion.enter);
      return FadeTransition(
        opacity: eased,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(eased),
          child: child,
        ),
      );
    },
    pageBuilder: (context, animation, secondary) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Material(
            color: Colors.transparent,
            child: Container(
              decoration: BoxDecoration(
                color: Ds.panel,
                borderRadius: BorderRadius.circular(Ds.rLg + 4),
                border: Border.all(color: Ds.hairline),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x80000000),
                    blurRadius: 32,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: Ds2.sectionTitle),
                  const SizedBox(height: 8),
                  Text(body, style: Ds2.rowHint.copyWith(fontSize: 12)),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      FlatActionButton(
                        label: 'Cancel',
                        expanded: false,
                        onTap: () => Navigator.of(context).pop(false),
                      ),
                      const SizedBox(width: 8),
                      PrimaryButton(
                        label: confirmLabel,
                        color: Ds.danger,
                        onTap: () => Navigator.of(context).pop(true),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
  return result ?? false;
}

/// Placeholder shown while a section's data loads.
///
/// A shaped skeleton rather than a spinner, so the layout does not jump when
/// the real content arrives.
class SkeletonBlock extends StatefulWidget {
  const SkeletonBlock({
    super.key,
    this.height = Ds2.rowHeight,
    this.width,
    this.borderRadius,
  });

  final double height;
  final double? width;
  final BorderRadius? borderRadius;

  @override
  State<SkeletonBlock> createState() => _SkeletonBlockState();
}

class _SkeletonBlockState extends State<SkeletonBlock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        // A travelling highlight rather than an opacity pulse: the pulse reads
        // as a flashing element, which is exactly what motion-sensitivity
        // guidance warns against.
        final position = _controller.value * 2 - 0.5;
        return Container(
          height: widget.height,
          width: widget.width,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius ?? BorderRadius.circular(Ds.rMd),
            gradient: LinearGradient(
              begin: Alignment(position - 0.6, 0),
              end: Alignment(position + 0.6, 0),
              colors: const [Ds.raised, Ds.raisedHover, Ds.raised],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

/// Keyboard shortcut rendered as individual keycaps.
class Keycaps extends StatelessWidget {
  const Keycaps({super.key, required this.combo});

  final String combo;

  @override
  Widget build(BuildContext context) {
    final keys = combo
        .replaceAll(RegExp(r'[()]'), '')
        .split('+')
        .map((key) => key.trim())
        .where((key) => key.isNotEmpty)
        .toList();

    if (keys.isEmpty) {
      return Text('Unassigned', style: Ds2.rowHint.copyWith(fontSize: 11));
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        for (var index = 0; index < keys.length; index++) ...[
          if (index > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text('+', style: Ds2.rowHint.copyWith(fontSize: 10)),
            ),
          Container(
            constraints: const BoxConstraints(minWidth: 22),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: Ds.raised,
              borderRadius: BorderRadius.circular(Ds.rSm + 1),
              border: Border.all(color: Ds.hairline),
            ),
            child: Text(
              keys[index],
              textAlign: TextAlign.center,
              style: Ds2.monoValue.copyWith(fontSize: 10.5),
            ),
          ),
        ],
      ],
    );
  }
}

/// Empty state for a filtered list that matched nothing.
class NoResults extends StatelessWidget {
  const NoResults({super.key, required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 28,
            color: Ds.textTertiary.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 12),
          Text('Nothing matches "$query"', style: Ds2.rowLabel),
          const SizedBox(height: 4),
          Text(
            'Try a shorter word, or clear the filter.',
            style: Ds2.rowHint,
          ),
        ],
      ),
    );
  }
}

/// Rotates through hues without ever repeating adjacent ones.
///
/// Used for chart series and diagram nodes that carry no explicit colour. The
/// golden-angle step keeps neighbouring indices visually distinct, which a
/// simple modulo over a fixed palette does not once the list is longer than the
/// palette.
Color distinctColorForIndex(int index, {double saturation = 0.62}) {
  const goldenAngle = 137.508;
  final hue = (index * goldenAngle) % 360;
  return HSLColor.fromAHSL(1, hue, saturation, 0.58).toColor();
}

/// Formats a byte count for display, at the smallest unit that stays readable.
String formatByteSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB'];
  var value = bytes / 1024;
  var unitIndex = 0;
  while (value >= 1024 && unitIndex < units.length - 1) {
    value /= 1024;
    unitIndex++;
  }
  final rounded = value >= 10 ? value.round().toString() : value.toStringAsFixed(1);
  return '$rounded ${units[unitIndex]}';
}

/// Largest text scale the shell honours before it would break the layout.
///
/// Users who set a very large system scale still get a readable increase; the
/// cap only prevents the two-column rows from collapsing into unreadable
/// slivers.
double clampedTextScale(BuildContext context) =>
    math.min(MediaQuery.textScalerOf(context).scale(1), 1.3);
