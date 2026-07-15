import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:slide/core/services/cursor_warp_service.dart';

/// Design tokens for the editor chrome: a calm, near-neutral dark surface
/// language with one blue accent, hairline separators and quiet typography.
/// Nothing here derives from Material defaults on purpose - controls are
/// hand-built so popovers, fields and buttons share exactly one voice.
abstract final class Ds {
  // Surfaces.
  static const Color bg = Color(0xFF1E1E1E);
  static const Color panel = Color(0xFF2C2C2C);
  static const Color raised = Color(0xFF383838);
  static const Color raisedHover = Color(0xFF414141);

  // Overlays.
  static const Color hover = Color(0x0DFFFFFF); // 5%
  static const Color active = Color(0x14FFFFFF); // 8%

  // Lines.
  static const Color hairline = Color(0x1AFFFFFF); // 10%

  // Text.
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xA3FFFFFF); // 64%
  static const Color textTertiary = Color(0x66FFFFFF); // 40%
  static const Color textDisabled = Color(0x33FFFFFF);

  // Accents.
  static const Color accent = Color(0xFF0D99FF);
  static const Color accentSoft = Color(0x290D99FF); // 16%
  static const Color accentHover = Color(0xFF0B87E0);
  static const Color danger = Color(0xFFF24822);
  static const Color play = Color(0xFF14AE5C);

  // Radii.
  static const double rSm = 3;
  static const double rMd = 5;
  static const double rLg = 8;

  static const String family = 'Inter';

  static const TextStyle label = TextStyle(
    fontFamily: family,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.6,
    color: textTertiary,
  );

  static const TextStyle title = TextStyle(
    fontFamily: family,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: textPrimary,
  );

  static const TextStyle value = TextStyle(
    fontFamily: family,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: textPrimary,
  );

  static const TextStyle valueDim = TextStyle(
    fontFamily: family,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: textSecondary,
  );

  static const TextStyle tiny = TextStyle(
    fontFamily: family,
    fontSize: 10.5,
    fontWeight: FontWeight.w500,
    color: textSecondary,
  );
}

// ---------------------------------------------------------------------------
// Buttons
// ---------------------------------------------------------------------------

/// Borderless icon button used across every toolbar and panel rail.
class GhostIconButton extends StatefulWidget {
  final IconData icon;
  final String? tooltip;
  final VoidCallback? onTap;
  final bool active;
  final bool danger;
  final double size;
  final double iconSize;
  final Color? iconColor;

  const GhostIconButton({
    super.key,
    required this.icon,
    this.tooltip,
    this.onTap,
    this.active = false,
    this.danger = false,
    this.size = 28,
    this.iconSize = 16,
    this.iconColor,
  });

  @override
  State<GhostIconButton> createState() => _GhostIconButtonState();
}

class _GhostIconButtonState extends State<GhostIconButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final Color? tint =
        widget.danger ? Ds.danger : (widget.active ? Ds.accent : widget.iconColor);
    return Tooltip(
      message: widget.tooltip ?? '',
      waitDuration: const Duration(milliseconds: 450),
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: Center(
              child: Container(
                width: widget.size - 4,
                height: widget.size - 4,
                decoration: BoxDecoration(
                  color: !enabled
                      ? null
                      : widget.active
                          ? Ds.accentSoft
                          : _hover
                              ? Ds.hover
                              : null,
                  borderRadius: BorderRadius.circular(Ds.rSm),
                ),
                child: Icon(
                  widget.icon,
                  size: widget.iconSize,
                  color: !enabled
                      ? Ds.textDisabled
                      : tint ?? (_hover ? Ds.textPrimary : Ds.textSecondary),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small filled accent button ("Present").
class PrimaryButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color? color;
  final Color? foreground;

  const PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.color,
    this.foreground,
  });

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.color ?? Ds.accent;
    return Tooltip(
      message: '',
      waitDuration: const Duration(milliseconds: 450),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            height: 28,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: widget.onTap == null
                  ? Ds.raised
                  : _hover
                      ? (widget.color != null
                          ? Color.lerp(bg, Colors.black, 0.15)
                          : Ds.accentHover)
                      : bg,
              borderRadius: BorderRadius.circular(Ds.rSm),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon,
                      size: 14,
                      color: widget.foreground ??
                          (widget.onTap == null ? Ds.textTertiary : Colors.white)),
                  const SizedBox(width: 6),
                ],
                Text(
                  widget.label,
                  style: TextStyle(
                    fontFamily: Ds.family,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: widget.foreground ??
                        (widget.onTap == null ? Ds.textTertiary : Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Flat bordered button for panel footers ("Curves", "Capture pose").
class FlatActionButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool danger;
  final bool expanded;

  const FlatActionButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.danger = false,
    this.expanded = true,
  });

  @override
  State<FlatActionButton> createState() => _FlatActionButtonState();
}

class _FlatActionButtonState extends State<FlatActionButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final fg = widget.onTap == null
        ? Ds.textDisabled
        : widget.danger
            ? Ds.danger
            : Ds.textSecondary;
    return MouseRegion(
      cursor: widget.onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: _hover && widget.onTap != null ? Ds.hover : null,
            border: Border.all(color: Ds.hairline),
            borderRadius: BorderRadius.circular(Ds.rSm),
          ),
          child: Row(
            mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 13, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                widget.label,
                style: TextStyle(fontFamily: Ds.family, fontSize: 11.5, fontWeight: FontWeight.w500, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Layout primitives
// ---------------------------------------------------------------------------

class Hairline extends StatelessWidget {
  final bool vertical;
  final Color? color;
  const Hairline({super.key, this.vertical = false, this.color});

  @override
  Widget build(BuildContext context) => Container(
        width: vertical ? 1 : double.infinity,
        height: vertical ? double.infinity : 1,
        color: color ?? Ds.hairline,
      );
}

/// Uppercase micro-header for a panel section with optional trailing actions.
class SectionHeader extends StatelessWidget {
  final String text;
  final List<Widget> trailing;

  const SectionHeader(this.text, {super.key, this.trailing = const []});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
      child: Row(
        children: [
          Expanded(child: Text(text.toUpperCase(), style: Ds.label)),
          ...trailing,
        ],
      ),
    );
  }
}

/// Text tabs with an animated accent underline (Design | Animate | Slide).
class SegmentedTabs<T> extends StatelessWidget {
  final Map<T, String> items;
  final T active;
  final ValueChanged<T> onChanged;

  const SegmentedTabs({
    super.key,
    required this.items,
    required this.active,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: Row(
        children: [
          for (final entry in items.entries)
            Expanded(
              child: _Tab(
                label: entry.value,
                active: entry.key == active,
                onTap: () => onChanged(entry.key),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tab extends StatefulWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _Tab({required this.label, required this.active, required this.onTap});

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          alignment: Alignment.center,
          decoration: UnderlineTabIndicator(
            borderSide: BorderSide(
              width: 1.5,
              color: widget.active ? Ds.accent : Colors.transparent,
            ),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              fontFamily: Ds.family,
              fontSize: 11.5,
              fontWeight: widget.active ? FontWeight.w600 : FontWeight.w500,
              letterSpacing: 0.2,
              color: widget.active
                  ? Ds.textPrimary
                  : _hover
                      ? Ds.textSecondary
                      : Ds.textTertiary,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Fields
// ---------------------------------------------------------------------------

/// Compact numeric field with a drag-to-scrub prefix label and tap-to-type
/// value area, e.g. [X] 128. Dragging warps the cursor at screen edges so a
/// single gesture can travel arbitrarily far, Shift refines to 0.1 steps.
class NumberField extends StatefulWidget {
  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback? onCommitStart;
  final double min;
  final double max;
  final String prefix;
  final String? suffix;
  final double pixelsPerUnit;

  const NumberField({
    super.key,
    required this.value,
    required this.onChanged,
    this.onCommitStart,
    this.min = -100000,
    this.max = 100000,
    this.prefix = '',
    this.suffix,
    this.pixelsPerUnit = 1,
  });

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  bool _editing = false;
  bool _hover = false;
  double? _lastPointerX;
  late final TextEditingController _controller = TextEditingController();
  late final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _beginEdit() {
    setState(() {
      _editing = true;
      _controller.text = _format(widget.value);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
      _controller.selection = TextSelection(
          baseOffset: 0, extentOffset: _controller.text.length);
    });
  }

  void _commit(String text) {
    final parsed = double.tryParse(text.replaceAll(',', '.'));
    setState(() => _editing = false);
    FocusManager.instance.primaryFocus?.unfocus();
    if (parsed != null) {
      widget.onChanged(parsed.clamp(widget.min, widget.max));
    }
  }

  static String _format(double v) =>
      v % 1 == 0 ? v.round().toString() : v.toStringAsFixed(1);

  void _onDragUpdate(DragUpdateDetails d) {
    final bounds = CursorWarpService.instance.screenSize;
    double dx = d.delta.dx;
    if (_lastPointerX != null &&
        (d.globalPosition.dx - _lastPointerX!).abs() >
            (bounds?.width ?? 2000) / 2) {
      dx = 0;
    }
    _lastPointerX = d.globalPosition.dx;
    if (bounds != null) {
      const edge = 2.0;
      if (d.globalPosition.dx <= edge) {
        CursorWarpService.instance.warpTo(bounds.width - 6, d.globalPosition.dy);
        _lastPointerX = bounds.width - 6;
      } else if (d.globalPosition.dx >= bounds.width - edge) {
        CursorWarpService.instance.warpTo(6, d.globalPosition.dy);
        _lastPointerX = 6;
      }
    }
    final fine = HardwareKeyboard.instance.isShiftPressed ? 0.1 : 1.0;
    final next =
        (widget.value + dx * widget.pixelsPerUnit * fine).clamp(widget.min, widget.max);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final hasPrefix = widget.prefix.isNotEmpty;
    return Container(
      height: 28,
      decoration: BoxDecoration(
        color: Ds.raised,
        borderRadius: BorderRadius.circular(Ds.rSm),
        border: Border.all(color: _editing ? Ds.accent : Colors.transparent),
      ),
      child: _editing
          ? TextField(
              controller: _controller,
              focusNode: _focusNode,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^-?\d*[.,]?\d*')),
              ],
              style: Ds.value,
              textAlignVertical: TextAlignVertical.center,
              decoration: InputDecoration(
                isCollapsed: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                border: InputBorder.none,
                suffixText: widget.suffix,
                suffixStyle: const TextStyle(
                    fontSize: 10, color: Ds.textTertiary, fontFamily: Ds.family),
              ),
              onSubmitted: _commit,
            )
          : Row(
              children: [
                if (hasPrefix)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragStart: (_) {
                      widget.onCommitStart?.call();
                      _lastPointerX = null;
                    },
                    onHorizontalDragUpdate: _onDragUpdate,
                    onHorizontalDragEnd: (_) => _lastPointerX = null,
                    onTap: _beginEdit,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.resizeLeftRight,
                      child: Container(
                        padding: const EdgeInsets.only(left: 7, right: 5),
                        alignment: Alignment.center,
                        child: Text(
                          widget.prefix,
                          style: TextStyle(
                            fontFamily: Ds.family,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _hover ? Ds.accent : Ds.textTertiary,
                          ),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragStart: hasPrefix
                        ? null
                        : (_) {
                            widget.onCommitStart?.call();
                            _lastPointerX = null;
                          },
                    onHorizontalDragUpdate: hasPrefix ? null : _onDragUpdate,
                    onHorizontalDragEnd: hasPrefix ? null : (_) => _lastPointerX = null,
                    onTap: _beginEdit,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      onEnter: (_) => setState(() => _hover = true),
                      onExit: (_) => setState(() => _hover = false),
                      child: Padding(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
                        child: Text(
                          '${_format(widget.value)}${widget.suffix ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: Ds.value,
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

/// Single-line flat text input used for titles and hex codes.
class LineInput extends StatefulWidget {
  final String initial;
  final String? hint;
  final ValueChanged<String> onSubmit;
  final ValueChanged<String>? liveChange;
  final bool autofocus;
  final TextStyle? style;
  final TextEditingController? controller;

  const LineInput({
    super.key,
    required this.initial,
    required this.onSubmit,
    this.hint,
    this.liveChange,
    this.autofocus = false,
    this.style,
    this.controller,
  });

  @override
  State<LineInput> createState() => _LineInputState();
}

class _LineInputState extends State<LineInput> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController(text: widget.initial);
  late final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus && widget.initial != _controller.text) {
        widget.onSubmit(_controller.text);
      }
    });
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      focusNode: _focus,
      autofocus: widget.autofocus,
      style: widget.style ?? Ds.value,
      textAlignVertical: TextAlignVertical.center,
      decoration: InputDecoration(
        isCollapsed: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        hintText: widget.hint,
        hintStyle: const TextStyle(
            fontFamily: Ds.family, fontSize: 12, color: Ds.textTertiary),
        filled: true,
        fillColor: Ds.raised,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Ds.rSm),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Ds.rSm),
          borderSide: const BorderSide(color: Ds.accent),
        ),
      ),
      onChanged: widget.liveChange,
      onSubmitted: (v) {
        widget.onSubmit(v);
        _focus.unfocus();
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Popover menus
// ---------------------------------------------------------------------------

/// One row of a popover menu.
class MenuEntry<T> {
  final T value;
  final String label;
  final IconData? icon;
  final bool danger;
  final bool enabled;
  final String? shortcut;

  const MenuEntry(
    this.value,
    this.label, {
    this.icon,
    this.danger = false,
    this.enabled = true,
    this.shortcut,
  });
}

/// Divider row inside a popover menu.
class MenuBreak {
  const MenuBreak();
}

/// Opens a hand-built floating menu at [position] (global coordinates).
/// Returns the picked value, or null when dismissed.
Future<T?> showDsMenu<T>({
  required BuildContext context,
  required Offset position,
  required List<Object> entries,
  double width = 190,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final completer = Completer<T?>();
  OverlayEntry? entry;

  entry = OverlayEntry(builder: (ctx) {
    return _MenuSheet<T>(
      entries: entries,
      position: position,
      width: width,
      onPick: (v) {
        if (!completer.isCompleted) completer.complete(v);
        entry?.remove();
      },
    );
  });
  overlay.insert(entry);
  return completer.future;
}

class _MenuSheet<T> extends StatefulWidget {
  final List<Object> entries;
  final Offset position;
  final double width;
  final ValueChanged<T?> onPick;

  const _MenuSheet({
    required this.entries,
    required this.position,
    required this.width,
    required this.onPick,
  });

  @override
  State<_MenuSheet<T>> createState() => _MenuSheetState<T>();
}

class _MenuSheetState<T> extends State<_MenuSheet<T>> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_keyHandler);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_keyHandler);
    super.dispose();
  }

  bool _keyHandler(KeyEvent e) {
    if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) {
      widget.onPick(null);
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    const pad = 8.0;
    var dx = widget.position.dx;
    var dy = widget.position.dy;
    final estimatedHeight = widget.entries.length * 30.0 + 12;
    if (dx + widget.width > size.width - pad) dx = size.width - pad - widget.width;
    if (dy + estimatedHeight > size.height - pad) dy -= estimatedHeight + 20;
    if (dy < pad) dy = pad;

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onPick(null),
            onSecondaryTap: () => widget.onPick(null),
            child: const SizedBox.expand(),
          ),
        ),
        Positioned(
          left: dx.clamp(pad, size.width - pad - widget.width),
          top: dy,
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: widget.width,
              padding: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF333333),
                borderRadius: BorderRadius.circular(Ds.rMd),
                border: Border.all(color: Ds.hairline),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 18,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final obj in widget.entries)
                    if (obj is MenuBreak)
                      const Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        child: Hairline(),
                      )
                    else if (obj is MenuEntry<T>)
                      _MenuRow(
                        entry: obj,
                        onTap: () =>
                            widget.onPick(obj.enabled ? obj.value : null),
                      ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MenuRow extends StatefulWidget {
  final MenuEntry<dynamic> entry;
  final VoidCallback onTap;

  const _MenuRow({required this.entry, required this.onTap});

  @override
  State<_MenuRow> createState() => _MenuRowState();
}

class _MenuRowState extends State<_MenuRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final fg = !e.enabled
        ? Ds.textDisabled
        : e.danger
            ? Ds.danger
            : _hover
                ? Ds.textPrimary
                : Ds.textSecondary;
    return MouseRegion(
      cursor: e.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: e.enabled ? widget.onTap : null,
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          color: _hover && e.enabled ? Ds.hover : null,
          child: Row(
            children: [
              SizedBox(
                width: 18,
                child: e.icon != null
                    ? Icon(e.icon, size: 14, color: fg)
                    : null,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  e.label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: Ds.family,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
              if (e.shortcut != null)
                Text(
                  e.shortcut!,
                  style: const TextStyle(
                      fontFamily: Ds.family,
                      fontSize: 10.5,
                      color: Ds.textTertiary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dropdown select rendered as a raised button that opens a popover list.
class SelectField<T> extends StatelessWidget {
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;
  final String? tooltip;
  final bool dense;

  const SelectField({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.tooltip,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final current =
        options.where((o) => o.$1 == value).map((o) => o.$2).firstOrNull;
    return _SelectButton(
      label: current ?? '?',
      tooltip: tooltip,
      dense: dense,
      onTap: () async {
        final box = context.findRenderObject()! as RenderBox;
        final topLeft = box.localToGlobal(Offset(0, box.size.height + 4));
        final picked = await showDsMenu<String>(
          context: context,
          position: topLeft,
          width: math.max(box.size.width, 150),
          entries: [
            for (final o in options) MenuEntry(o.$1.toString(), o.$2),
          ],
        );
        if (picked != null) {
          final match = options.where((o) => o.$1.toString() == picked).toList();
          if (match.isNotEmpty) onChanged(match.first.$1);
        }
      },
    );
  }
}

class _SelectButton extends StatefulWidget {
  final String label;
  final String? tooltip;
  final bool dense;
  final VoidCallback onTap;

  const _SelectButton({
    required this.label,
    required this.onTap,
    this.tooltip,
    this.dense = false,
  });

  @override
  State<_SelectButton> createState() => _SelectButtonState();
}

class _SelectButtonState extends State<_SelectButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip ?? '',
      waitDuration: const Duration(milliseconds: 450),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            height: widget.dense ? 24 : 28,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: _hover ? Ds.raisedHover : Ds.raised,
              borderRadius: BorderRadius.circular(Ds.rSm),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.label,
                    overflow: TextOverflow.ellipsis,
                    style: Ds.valueDim,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.expand_more_rounded,
                    size: 13, color: Ds.textTertiary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Minimal slider: thin track + small round thumb, no material chrome.
class MiniSlider extends StatefulWidget {
  final double value;
  final ValueChanged<double> onChanged;
  final double min;
  final double max;

  const MiniSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
  });

  @override
  State<MiniSlider> createState() => _MiniSliderState();
}

class _MiniSliderState extends State<MiniSlider> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = ((widget.value - widget.min) / (widget.max - widget.min))
        .clamp(0.0, 1.0);
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (d) => _apply(d.localPosition.dx),
        onHorizontalDragUpdate: (d) => _apply(d.localPosition.dx),
        onTapDown: (d) => _apply(d.localPosition.dx),
        child: SizedBox(
          height: 22,
          child: LayoutBuilder(builder: (context, c) {
            final w = c.maxWidth;
            return Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 3,
                  margin: const EdgeInsets.symmetric(vertical: 9.5),
                  decoration: BoxDecoration(
                    color: Ds.raised,
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: t,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Ds.accent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: (t * w).clamp(5.0, w - 5.0) - 5,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _hover ? Colors.white : const Color(0xFFE8E8E8),
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(color: Color(0x55000000), blurRadius: 4),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  void _apply(double localDx) {
    final w = (context.findRenderObject() as RenderBox).size.width;
    final t = (localDx / w).clamp(0.0, 1.0);
    widget.onChanged(widget.min + t * (widget.max - widget.min));
  }
}

/// Custom two-state switch with Figma proportions.
class DsSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const DsSwitch({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 28,
          height: 16,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: value ? Ds.accent : Ds.raised,
            borderRadius: BorderRadius.circular(99),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 12,
              height: 12,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Label row wrapping any control: caption left, control right.
class PropertyRow extends StatelessWidget {
  final String label;
  final Widget child;

  const PropertyRow({super.key, required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 58,
          child: Text(label, style: Ds.tiny),
        ),
        Expanded(child: child),
      ],
    );
  }
}

/// Tap target with a quiet hover wash - no material splash.
class InkWellLike extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;

  const InkWellLike({super.key, required this.onTap, required this.child});

  @override
  State<InkWellLike> createState() => _InkWellLikeState();
}

class _InkWellLikeState extends State<InkWellLike> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          color: _hover ? Ds.hover.withValues(alpha: 0.5) : null,
          child: widget.child,
        ),
      ),
    );
  }
}
