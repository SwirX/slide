import 'package:flutter/material.dart' hide Element;
import 'package:flutter/services.dart';

import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/pen_element.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/components/color_field.dart';
import 'package:slide/ui/components/font_family_picker.dart';
import 'package:slide/ui/painters/shape_painter.dart';
import 'package:slide/ui/theme/design.dart';

/// Callbacks shared by every inspector section.
class InspectorActions {
  final ValueChanged<Element> onUpdate;
  final void Function(bool isStroke)? onStartCanvasColorPick;
  final VoidCallback? onPickLocalImage;
  final VoidCallback? onDeleteSelected;
  final VoidCallback? onBringToFront;
  final VoidCallback? onBringForward;
  final VoidCallback? onSendBackward;
  final VoidCallback? onSendToBack;

  const InspectorActions({
    required this.onUpdate,
    this.onStartCanvasColorPick,
    this.onPickLocalImage,
    this.onDeleteSelected,
    this.onBringToFront,
    this.onBringForward,
    this.onSendBackward,
    this.onSendToBack,
  });
}

/// The "Design" tab: Figma-flavoured property grid - paired number fields,
/// quiet section labels and inline color rows.
class DesignTab extends StatelessWidget {
  final Element? element;
  final int selectionCount;
  final InspectorActions actions;

  const DesignTab({
    super.key,
    required this.element,
    required this.selectionCount,
    required this.actions,
  });

  Element _with(Element e,
      {List<double>? box,
      double? rotation,
      double? cornerRadius,
      double? opacity,
      String? fill,
      String? strokeColor,
      double? strokeWidth}) {
    if (e is TextElement) {
      return e.copyWith(
          boundingBox: box,
          rotation: rotation,
          cornerRadius: cornerRadius,
          opacity: opacity,
          fillColorHex: fill,
          strokeColorHex: strokeColor,
          strokeWidth: strokeWidth);
    }
    if (e is ImageElement) {
      return e.copyWith(
          boundingBox: box,
          rotation: rotation,
          cornerRadius: cornerRadius,
          opacity: opacity,
          fillColorHex: fill,
          strokeColorHex: strokeColor,
          strokeWidth: strokeWidth);
    }
    if (e is ShapeElement) {
      return e.copyWith(
          boundingBox: box,
          rotation: rotation,
          cornerRadius: cornerRadius,
          opacity: opacity,
          fillColorHex: fill,
          strokeColorHex: strokeColor,
          strokeWidth: strokeWidth);
    }
    if (e is GroupElement) {
      return e.copyWith(
          boundingBox: box,
          rotation: rotation,
          cornerRadius: cornerRadius,
          opacity: opacity,
          fillColorHex: fill,
          strokeColorHex: strokeColor,
          strokeWidth: strokeWidth);
    }
    return e;
  }

  @override
  Widget build(BuildContext context) {
    final e = element;
    if (selectionCount > 1) return _multiSelection();
    if (e == null || e.id.isEmpty) return _empty();

    final box = e.boundingBox;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _orderRow(),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Hairline(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: NumberField(
                    prefix: 'X',
                    value: box[0],
                    onChanged: (v) => actions
                        .onUpdate(_with(e, box: [v, box[1], box[2], box[3]])),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: NumberField(
                    prefix: 'Y',
                    value: box[1],
                    onChanged: (v) => actions
                        .onUpdate(_with(e, box: [box[0], v, box[2], box[3]])),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: NumberField(
                    prefix: 'W',
                    min: 1,
                    value: box[2],
                    onChanged: (v) => actions
                        .onUpdate(_with(e, box: [box[0], box[1], v, box[3]])),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: NumberField(
                    prefix: 'H',
                    min: 1,
                    value: box[3],
                    onChanged: (v) => actions
                        .onUpdate(_with(e, box: [box[0], box[1], box[2], v])),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: NumberField(
                    prefix: '∠',
                    suffix: '°',
                    min: -360,
                    max: 360,
                    pixelsPerUnit: 0.5,
                    value: e.rotation,
                    onChanged: (v) =>
                        actions.onUpdate(_with(e, rotation: v)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: NumberField(
                    prefix: '⌒',
                    min: 0,
                    max: 400,
                    value: e.cornerRadius,
                    onChanged: (v) =>
                        actions.onUpdate(_with(e, cornerRadius: v)),
                  ),
                ),
              ],
            ),
          ),

          // ---------------------------------------------------- appearance
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 58,
                      child:
                          Text('OPACITY', style: Ds.tiny),
                    ),
                    Expanded(
                      child: MiniSlider(
                        value: e.opacity.clamp(0, 1),
                        onChanged: (v) =>
                            actions.onUpdate(_with(e, opacity: v)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('${(e.opacity * 100).round()}%',
                        style: Ds.tiny
                            .copyWith(color: Ds.textSecondary, fontSize: 11)),
                  ],
                ),
                const SizedBox(height: 8),
                ColorRow(
                  label: 'FILL',
                  colorHex: e.fillColorHex,
                  onPickFromCanvas: actions.onStartCanvasColorPick == null
                      ? null
                      : () => actions.onStartCanvasColorPick!(false),
                  onChanged: (hex) => actions.onUpdate(_with(e, fill: hex)),
                ),
                const SizedBox(height: 6),
                StrokeSection(
                  element: e,
                  onChanged: ({String? strokeColor, double? strokeWidth}) =>
                      actions.onUpdate(_with(
                          e,
                          strokeColor: strokeColor ?? e.strokeColorHex,
                          strokeWidth: strokeWidth ?? e.strokeWidth)),
                  onPickFromCanvas: actions.onStartCanvasColorPick == null
                      ? null
                      : () => actions.onStartCanvasColorPick!(true),
                ),
                if (e is ImageElement &&
                    (e.imageUrl.isEmpty ||
                        e.imageSource == ImageSource.file)) ...[
                  const SizedBox(height: 8),
                  FlatActionButton(
                    label: e.imageUrl.isEmpty
                        ? 'Choose image…'
                        : 'Replace image…',
                    icon: Icons.image_outlined,
                    onTap: actions.onPickLocalImage,
                  ),
                ],
              ],
            ),
          ),

          // ------------------------------------------------------ shape type
          if (e is ShapeElement && !_isOpenShape(e.shapeType)) ...[
            SectionHeader('Shape'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _shapeChips(context, e),
            ),
          ],

          // ------------------------------------------------------ typography
          if (e is TextElement) ..._typography(context, e),

          // ---------------------------------------------------------- anchor
          if (e is! TextElement && e is! PenElement) ...[
            SectionHeader('Rotation pivot'),
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: _anchorGrid(context, e),
            ),
          ],
        ],
      ),
    );
  }

  bool _isOpenShape(String t) => t == 'line' || t == 'arrow';

  Widget _orderRow() {
    Widget orderBtn(IconData icon, String tip, VoidCallback? onTap) =>
        GhostIconButton(icon: icon, tooltip: tip, onTap: onTap, size: 30);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [
            orderBtn(Icons.flip_to_front_rounded, 'Bring to front',
                actions.onBringToFront),
            orderBtn(Icons.arrow_upward_rounded, 'Bring forward',
                actions.onBringForward),
            orderBtn(Icons.arrow_downward_rounded, 'Send backward',
                actions.onSendBackward),
            orderBtn(
                Icons.flip_to_back_rounded, 'Send to back', actions.onSendToBack),
          ]),
          orderBtn(
              Icons.delete_outline_rounded, 'Delete', actions.onDeleteSelected),
        ],
      ),
    );
  }

  Widget _multiSelection() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$selectionCount elements selected',
                style: Ds.valueDim, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              GhostIconButton(
                  icon: Icons.flip_to_front_rounded,
                  tooltip: 'Bring to front',
                  size: 32,
                  iconSize: 18,
                  onTap: actions.onBringToFront),
              GhostIconButton(
                  icon: Icons.arrow_upward_rounded,
                  tooltip: 'Bring forward',
                  size: 32,
                  iconSize: 18,
                  onTap: actions.onBringForward),
              GhostIconButton(
                  icon: Icons.arrow_downward_rounded,
                  tooltip: 'Send backward',
                  size: 32,
                  iconSize: 18,
                  onTap: actions.onSendBackward),
              GhostIconButton(
                  icon: Icons.flip_to_back_rounded,
                  tooltip: 'Send to back',
                  size: 32,
                  iconSize: 18,
                  onTap: actions.onSendToBack),
              GhostIconButton(
                  icon: Icons.delete_outline_rounded,
                  tooltip: 'Delete',
                  danger: true,
                  size: 32,
                  iconSize: 18,
                  onTap: actions.onDeleteSelected),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _empty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Select an element\nto edit its design',
          textAlign: TextAlign.center,
          style: Ds.tiny.copyWith(color: Ds.textTertiary, height: 1.7),
        ),
      ),
    );
  }

  List<Widget> _typography(BuildContext context, TextElement e) {
    return [
      SectionHeader('Typography'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FontFamilyPicker(
              value: e.fontFamily,
              onChanged: (family) =>
                  actions.onUpdate(e.copyWith(fontFamily: family)),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: SelectField<int>(
                    dense: true,
                    value: e.fontWeightValue,
                    options: const [
                      (300, 'Light'),
                      (400, 'Regular'),
                      (500, 'Medium'),
                      (600, 'Semibold'),
                      (700, 'Bold'),
                      (800, 'Extra Bold'),
                    ],
                    onChanged: (w) =>
                        actions.onUpdate(e.copyWith(fontWeightValue: w)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: NumberField(
                    prefix: 'Aa',
                    min: 8,
                    max: 300,
                    value: e.fontSize.toDouble(),
                    onChanged: (v) =>
                        actions.onUpdate(e.copyWith(fontSize: v.round())),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _toggle(Icons.format_bold_rounded, 'Bold',
                    e.fontWeightValue >= 700,
                    (on) => actions.onUpdate(
                        e.copyWith(fontWeightValue: on ? 700 : 400))),
                const SizedBox(width: 5),
                _toggle(Icons.format_italic_rounded, 'Italic', e.isItalic,
                    (on) => actions.onUpdate(e.copyWith(isItalic: on))),
                const SizedBox(width: 5),
                _toggle(Icons.format_underline_rounded, 'Underline',
                    e.isUnderline,
                    (on) => actions.onUpdate(e.copyWith(isUnderline: on))),
                const SizedBox(width: 5),
                _toggle(Icons.strikethrough_s_rounded, 'Strikethrough',
                    e.isStrikethrough,
                    (on) => actions.onUpdate(e.copyWith(isStrikethrough: on))),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _align('Left', Icons.format_align_left_rounded,
                    e.horizontalAlignment == 'left', 'left', true),
                _align('Center', Icons.format_align_center_rounded,
                    e.horizontalAlignment == 'center', 'center', true),
                _align('Right', Icons.format_align_right_rounded,
                    e.horizontalAlignment == 'right', 'right', true),
                const SizedBox(width: 8),
                _align('Top', Icons.vertical_align_top_rounded,
                    e.verticalAlignment == 'top', 'top', false),
                _align('Middle', Icons.vertical_align_center_rounded,
                    e.verticalAlignment == 'center', 'center', false),
                _align('Bottom', Icons.vertical_align_bottom_rounded,
                    e.verticalAlignment == 'bottom', 'bottom', false),
              ],
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    ];
  }

  Widget _toggle(IconData icon, String tip, bool active, ValueChanged<bool> on) {
    return GhostIconButton(icon: icon, tooltip: tip, active: active, onTap: () => on(!active), size: 30, iconSize: 16);
  }

  Widget _align(String tip, IconData icon, bool active, String value,
      bool horizontal) {
    void set() {
      final el = element! as TextElement;
      actions.onUpdate(
        horizontal
            ? el.copyWith(horizontalAlignment: value)
            : el.copyWith(verticalAlignment: value),
      );
    }

    return GhostIconButton(
        icon: icon, tooltip: tip, active: active, onTap: set, size: 30, iconSize: 15);
  }

  Widget _shapeChips(BuildContext context, ShapeElement e) {
    const types = ['rectangle', 'circle', 'triangle', 'star'];
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: types.map((t) {
        final selected = e.shapeType == t;
        return _ShapeChip(
          selected: selected,
          onTap: () => actions.onUpdate(e.copyWith(shapeType: t)),
          painter: ShapePainter(
            shapeType: t,
            fillColor: selected ? Ds.accent : Colors.white70,
            strokeColor: selected ? Ds.accent : Colors.white70,
            strokeWidth: 0,
            cornerRadius: 2,
          ),
        );
      }).toList(),
    );
  }

  Widget _anchorGrid(BuildContext context, Element e) {
    Widget dot(double ax, double ay) {
      final active =
          (e.anchorX - ax).abs() < 0.01 && (e.anchorY - ay).abs() < 0.01;
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            final updated = _with(e);
            actions.onUpdate(_applyAnchors(updated, ax, ay));
          },
          child: Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? Colors.orangeAccent : Ds.raisedHover,
                border: Border.all(
                  color: active
                      ? Colors.orangeAccent
                      : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: 60,
      child: Column(
        children: [
          for (final ay in [0.0, 0.5, 1.0])
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final ax in [0.0, 0.5, 1.0]) dot(ax, ay),
              ],
            ),
        ],
      ),
    );
  }

  Element _applyAnchors(Element e, double ax, double ay) {
    if (e is TextElement) return e.copyWith(anchorX: ax, anchorY: ay);
    if (e is ImageElement) return e.copyWith(anchorX: ax, anchorY: ay);
    if (e is ShapeElement) return e.copyWith(anchorX: ax, anchorY: ay);
    if (e is GroupElement) return e.copyWith(anchorX: ax, anchorY: ay);
    return e;
  }
}

class _ShapeChip extends StatefulWidget {
  final bool selected;
  final VoidCallback onTap;
  final CustomPainter painter;

  const _ShapeChip({
    required this.selected,
    required this.onTap,
    required this.painter,
  });

  @override
  State<_ShapeChip> createState() => _ShapeChipState();
}

class _ShapeChipState extends State<_ShapeChip> {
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
          width: 44,
          height: 32,
          decoration: BoxDecoration(
            color: widget.selected
                ? Ds.accentSoft
                : _hover
                    ? Ds.raisedHover
                    : Ds.raised,
            borderRadius: BorderRadius.circular(Ds.rSm),
          ),
          child: CustomPaint(painter: widget.painter),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ rows

/// Figma-like color row: caption, swatch that opens the wheel dialog, hex.
class ColorRow extends StatelessWidget {
  final String label;
  final String colorHex;
  final ValueChanged<String> onChanged;
  final VoidCallback? onPickFromCanvas;

  const ColorRow({
    super.key,
    required this.label,
    required this.colorHex,
    required this.onChanged,
    this.onPickFromCanvas,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 58, child: Text(label, style: Ds.tiny)),
        ColorField(
          compact: true,
          colorHex: colorHex,
          onChanged: onChanged,
          onPickFromCanvas: onPickFromCanvas,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: GestureDetector(
            onTap: () {},
            behavior: HitTestBehavior.translucent,
            child: _HexText(hex: colorHex, onChanged: onChanged),
          ),
        ),
      ],
    );
  }
}

class _HexText extends StatefulWidget {
  final String hex;
  final ValueChanged<String> onChanged;

  const _HexText({required this.hex, required this.onChanged});

  @override
  State<_HexText> createState() => _HexTextState();
}

class _HexTextState extends State<_HexText> {
  bool _editing = false;
  late final TextEditingController _c = TextEditingController();
  late final FocusNode _f = FocusNode();

  @override
  void dispose() {
    _c.dispose();
    _f.dispose();
    super.dispose();
  }

  void _begin() {
    setState(() => _editing = true);
    _c.text = widget.hex.replaceAll('#', '').toUpperCase();
    WidgetsBinding.instance.addPostFrameCallback((_) => _f.requestFocus());
  }

  void _commit(String s) {
    setState(() => _editing = false);
    _f.unfocus();
    final trimmed = s.trim().replaceAll('#', '');
    if (trimmed.length == 6 && int.tryParse(trimmed, radix: 16) != null) {
      widget.onChanged('#${trimmed.toUpperCase()}');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      return Container(
        height: 26,
        decoration: BoxDecoration(
          color: Ds.bg,
          borderRadius: BorderRadius.circular(Ds.rSm),
          border: Border.all(color: Ds.accent),
        ),
        alignment: Alignment.centerLeft,
        child: TextField(
          controller: _c,
          focusNode: _f,
          style: Ds.value,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F#]')),
          ],
          maxLength: 7,
          decoration: const InputDecoration(
            isCollapsed: true,
            counterText: '',
            contentPadding: EdgeInsets.symmetric(horizontal: 7, vertical: 7),
            border: InputBorder.none,
            prefixText: '#',
            prefixStyle: TextStyle(fontSize: 11, color: Ds.textTertiary),
          ),
          onSubmitted: _commit,
        ),
      );
    }
    return InkWellLike(
      onTap: _begin,
      child: Container(
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: BoxDecoration(
          color: Ds.raised,
          borderRadius: BorderRadius.circular(Ds.rSm),
        ),
        alignment: Alignment.centerLeft,
        child: Text(
          '#${widget.hex.replaceAll('#', '').toUpperCase()}',
          style: Ds.valueDim,
        ),
      ),
    );
  }
}

class StrokeSection extends StatelessWidget {
  final Element element;
  final void Function({String? strokeColor, double? strokeWidth}) onChanged;
  final VoidCallback? onPickFromCanvas;

  const StrokeSection({
    super.key,
    required this.element,
    required this.onChanged,
    this.onPickFromCanvas,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 58,
              child: Text(
                'STROKE',
                style: Ds.tiny,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
              ),
            ),
            Expanded(
              child: NumberField(
                prefix: 'w',
                min: 0,
                max: 60,
                value: element.strokeWidth,
                onChanged: (v) => onChanged(strokeWidth: v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            const SizedBox(width: 58, child: SizedBox.shrink()),
            ColorField(
              compact: true,
              colorHex: element.strokeColorHex ?? '#FFFFFF',
              onChanged: (hex) => onChanged(strokeColor: hex),
              onPickFromCanvas: onPickFromCanvas,
            ),
            const SizedBox(width: 8),
            Expanded(child: _noColorToggle(element, onChanged)),
          ],
        ),
      ],
    );
  }

  Widget _noColorToggle(
      Element e, void Function({String? strokeColor, double? strokeWidth}) f) {
    final hasStroke = e.strokeColorHex != null && e.strokeWidth > 0;
    return Align(
      alignment: Alignment.centerRight,
      child: GhostIconButton(
        icon: Icons.format_color_reset_rounded,
        tooltip: hasStroke ? 'Remove stroke' : 'No stroke',
        size: 24,
        iconSize: 14,
        onTap: hasStroke ? () => onChanged(strokeWidth: 0) : null,
      ),
    );
  }
}
