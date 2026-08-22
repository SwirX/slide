import 'package:flutter/material.dart' hide Element;

import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/document/models/animation_presets.dart';
import 'package:slide/document/models/element.dart' as doc;
import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/ui/components/right_inspector/motion_glyph.dart';
import 'package:slide/ui/theme/design.dart';

/// Callbacks the animate tab needs from the editor.
class AnimateCallbacks {
  final ValueChanged<String> onApplyPreset;
  final void Function(String animId, AnimationTrigger trigger)
      onTriggerChanged;
  final void Function(String animId, int delayMs, int durationMs)
      onTimingChanged;
  final void Function(String animId, String easingId) onEasingChanged;
  final ValueChanged<String> onDeleteAnimation;
  final void Function(String animId) onOpenInTimeline;

  const AnimateCallbacks({
    required this.onApplyPreset,
    required this.onTriggerChanged,
    required this.onTimingChanged,
    required this.onEasingChanged,
    required this.onDeleteAnimation,
    required this.onOpenInTimeline,
  });
}

/// The "Animate" inspector tab: a glyph-driven preset browser plus the list
/// of animations already attached to the selection (or the whole slide).
class AnimateTab extends StatelessWidget {
  final Slide? slide;
  final String? selectedElementId;
  final String selectedLabel;
  final List<doc.Element> elements;
  final List<CurveDef> customCurves;
  final AnimateCallbacks callbacks;

  const AnimateTab({
    super.key,
    required this.slide,
    required this.selectedElementId,
    required this.selectedLabel,
    required this.elements,
    required this.customCurves,
    required this.callbacks,
  });

  @override
  Widget build(BuildContext context) {
    final List<ElementAnimation> anims;
    if (selectedElementId != null) {
      anims = [...?slide?.animations]
          .where((a) => a.targetElementId == selectedElementId)
          .toList();
    } else {
      anims = [...?slide?.animations];
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (selectedElementId != null) ..._presetBrowser(context),
          SectionHeader(
            selectedElementId == null
                ? 'Slide animations'
                : 'On ${_targetName()}',
            trailing: [
              if (anims.isNotEmpty && selectedElementId != null)
                GhostIconButton(
                  icon: Icons.open_in_full_rounded,
                  tooltip: 'Edit in timeline',
                  size: 22,
                  iconSize: 13,
                  onTap: () =>
                      callbacks.onOpenInTimeline(anims.first.id),
                ),
            ],
          ),
          if (anims.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Text(
                selectedElementId == null
                    ? 'Select an element, then pick an effect above.'
                    : 'No animations yet - pick an effect above, or open the '
                        'keyframe timeline and add a blank clip.',
                style: Ds.tiny.copyWith(color: Ds.textTertiary),
              ),
            )
          else
            for (var i = 0; i < anims.length; i++)
              _AnimRow(
                index: i + 1,
                anim: anims[i],
                labelFor: _elementLabel,
                customCurves: customCurves,
                callbacks: callbacks,
              ),
        ],
      ),
    );
  }

  String _targetName() =>
      selectedLabel.isEmpty ? 'selection' : selectedLabel;

  String _elementLabel(String elementId) {
    for (final e in elements) {
      if (e.id == elementId) return autoLabelOf(e);
    }
    return '(missing)';
  }

  List<Widget> _presetBrowser(BuildContext context) {
    Widget group(PresetCategory cat, String title) {
      final presets =
          kAnimationPresets.where((p) => p.category == cat).toList();
      return ExpansionTileList(
        title: title,
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 5,
          crossAxisSpacing: 5,
          childAspectRatio: 1.05,
          padding: EdgeInsets.zero,
          children: [
            for (final preset in presets)
              _PresetTile(
                preset: preset,
                onTap: () => callbacks.onApplyPreset(preset.id),
              ),
          ],
        ),
      );
    }

    return [
      const SizedBox(height: 2),
      group(PresetCategory.enter, 'Enter'),
      group(PresetCategory.emphasis, 'Emphasis'),
      group(PresetCategory.exit, 'Exit'),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Hairline(),
      ),
    ];
  }
}

// ----------------------------------------------------------------- tiles

class _PresetTile extends StatefulWidget {
  final AnimationPreset preset;
  final VoidCallback onTap;

  const _PresetTile({required this.preset, required this.onTap});

  @override
  State<_PresetTile> createState() => _PresetTileState();
}

class _PresetTileState extends State<_PresetTile> {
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
          decoration: BoxDecoration(
            color: _hover ? Ds.raisedHover : Ds.raised,
            borderRadius: BorderRadius.circular(Ds.rSm),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              MotionGlyph(widget.preset.glyph,
                  size: 26, color: _hover ? Colors.white : Ds.accent),
              const SizedBox(height: 5),
              Text(
                widget.preset.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: Ds.family,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w500,
                  color: _hover ? Ds.textPrimary : Ds.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Minimal collapsible section header used by the preset browser.
class ExpansionTileList extends StatefulWidget {
  final String title;
  final Widget child;

  const ExpansionTileList(
      {super.key, required this.title, required this.child});

  @override
  State<ExpansionTileList> createState() => _ExpansionTileListState();
}

class _ExpansionTileListState extends State<ExpansionTileList>
    with SingleTickerProviderStateMixin {
  bool _open = true;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 140),
    value: 1,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: Row(
                children: [
                  AnimatedRotation(
                    turns: _open ? 0.25 : 0,
                    duration: const Duration(milliseconds: 120),
                    child: const Icon(Icons.expand_more_rounded,
                        size: 13, color: Ds.textTertiary),
                  ),
                  const SizedBox(width: 5),
                  Text(widget.title.toUpperCase(), style: Ds.label),
                  const Spacer(),
                ],
              ),
            ),
          ),
        ),
        ClipRect(
          child: SizeTransition(
            sizeFactor: CurvedAnimation(
                parent: _controller, curve: Curves.easeOut),
            axisAlignment: -1,
            child: _open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
                    child: widget.child,
                  )
                : const SizedBox(width: double.infinity),
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------- rows

class _AnimRow extends StatefulWidget {
  final int index;
  final ElementAnimation anim;
  final String Function(String elementId) labelFor;
  final List<CurveDef> customCurves;
  final AnimateCallbacks callbacks;

  const _AnimRow({
    required this.index,
    required this.anim,
    required this.labelFor,
    required this.customCurves,
    required this.callbacks,
  });

  @override
  State<_AnimRow> createState() => _AnimRowState();
}

class _AnimRowState extends State<_AnimRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final anim = widget.anim;
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 3, 8, 3),
      decoration: BoxDecoration(
        color: Ds.raised.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(Ds.rMd),
      ),
      child: Column(
        children: [
          InkWellLike(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(9, 7, 7, 7),
              child: Row(
                children: [
                  Text('#${widget.index}',
                      style: TextStyle(
                          fontFamily: Ds.family,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Ds.accent)),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      widget.labelFor(anim.targetElementId),
                      overflow: TextOverflow.ellipsis,
                      style: Ds.valueDim,
                    ),
                  ),
                  GhostIconButton(
                    icon: Icons.open_in_full_rounded,
                    tooltip: 'Edit in timeline',
                    size: 24,
                    iconSize: 13,
                    onTap: () =>
                        widget.callbacks.onOpenInTimeline(anim.id),
                  ),
                  GhostIconButton(
                    icon: Icons.delete_outline_rounded,
                    tooltip: 'Remove animation',
                    danger: true,
                    size: 24,
                    iconSize: 13,
                    onTap: () =>
                        widget.callbacks.onDeleteAnimation(anim.id),
                  ),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 120),
                    child: const Icon(Icons.expand_more_rounded,
                        size: 15, color: Ds.textTertiary),
                  ),
                ],
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 0, 9, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Hairline(),
                  const SizedBox(height: 8),
                  PropertyRow(
                    label: 'Start',
                    child: SelectField<AnimationTrigger>(
                      dense: true,
                      value: anim.trigger,
                      options: [
                        for (final t in AnimationTrigger.values) (t, t.label),
                      ],
                      onChanged: (t) =>
                          widget.callbacks.onTriggerChanged(anim.id, t),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: _MsField(
                          label: 'Delay',
                          value: anim.delayMs,
                          onChanged: (v) => widget.callbacks
                              .onTimingChanged(anim.id, v, anim.durationMs),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _MsField(
                          label: 'Length',
                          value: anim.durationMs,
                          onChanged: (v) => widget.callbacks
                              .onTimingChanged(anim.id, anim.delayMs, v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  PropertyRow(
                    label: 'Easing',
                    child: SelectField<String>(
                      dense: true,
                      value: _currentEasingId(),
                      options: [
                        for (final c in kBuiltInCurves) (c.id, c.name),
                        ...widget.customCurves.map((c) => (c.id, c.name)),
                      ],
                      onChanged: (id) =>
                          widget.callbacks.onEasingChanged(anim.id, id),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _currentEasingId() {
    final kfs = widget.anim.tracks.firstOrNull?.keyframes ?? [];
    if (kfs.length >= 2) {
      final set = kfs.skip(1).map((k) => k.easingId).toSet();
      if (set.length == 1) return set.first;
    }
    return 'easeInOut';
  }
}

class _MsField extends StatelessWidget {
  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  const _MsField(
      {required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(),
            style:
                Ds.tiny.copyWith(fontSize: 9.5, color: Ds.textTertiary)),
        const SizedBox(height: 3),
        _MsInput(value: value, onChanged: onChanged),
      ],
    );
  }
}

class _MsInput extends StatefulWidget {
  final int value;
  final ValueChanged<int> onChanged;

  const _MsInput({required this.value, required this.onChanged});

  @override
  State<_MsInput> createState() => _MsInputState();
}

class _MsInputState extends State<_MsInput> {
  late final TextEditingController _c =
      TextEditingController(text: '${widget.value}');
  late final FocusNode _f = FocusNode();

  @override
  void dispose() {
    _c.dispose();
    _f.dispose();
    super.dispose();
  }

  void _commit(String s) {
    final v = int.tryParse(s);
    if (v != null && v >= 0) widget.onChanged(v);
    _f.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26,
      decoration: BoxDecoration(
        color: Ds.bg,
        borderRadius: BorderRadius.circular(Ds.rSm),
      ),
      alignment: Alignment.centerLeft,
      child: TextField(
        controller: _c,
        focusNode: _f,
        keyboardType: TextInputType.number,
        style: Ds.value,
        decoration: InputDecoration(
          isCollapsed: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
          border: InputBorder.none,
          suffixText: 'ms',
          suffixStyle:
              const TextStyle(fontSize: 9, color: Ds.textTertiary),
        ),
        onSubmitted: _commit,
      ),
    );
  }
}

String autoLabelOf(doc.Element e) {
  final name = e.name;
  if (name != null && name.trim().isNotEmpty) return name;
  return e.type.name[0].toUpperCase() + e.type.name.substring(1);
}
