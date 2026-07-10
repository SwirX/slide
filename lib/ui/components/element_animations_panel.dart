import 'package:flutter/material.dart';

import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/slide.dart';

/// Right-panel view listing the current slide's animations with their
/// triggers and timing, plus an entry point to animate the selection.
class ElementAnimationsPanel extends StatelessWidget {
  final Slide? slide;
  final String? selectedElementId;
  final String selectedLabel;
  final ValueChanged<AnimationTrigger> onAddAnimation;
  final void Function(String animId, AnimationTrigger trigger) onTriggerChanged;
  final void Function(String animId, int delayMs, int durationMs)
      onTimingChanged;
  final ValueChanged<String> onDelete;
  final List<CurveDef> customCurves;
  final void Function(String animId, String easingId) onEasingChanged;
  final ValueChanged<CurveDef> onCreateCurve;
  final ValueChanged<String> onDeleteCurve;
  final VoidCallback onOpenCurveEditor;

  const ElementAnimationsPanel({
    super.key,
    required this.slide,
    required this.selectedElementId,
    required this.selectedLabel,
    required this.onAddAnimation,
    required this.onTriggerChanged,
    required this.onTimingChanged,
    required this.onDelete,
    this.customCurves = const [],
    required this.onEasingChanged,
    required this.onCreateCurve,
    required this.onDeleteCurve,
    required this.onOpenCurveEditor,
  });

  @override
  Widget build(BuildContext context) {
    final anims = [...?slide?.animations]..sort((a, b) {
        final order = {'onSlideStart': 0, 'withPrevious': 1, 'afterPrevious': 2};
        final cmp = (order[a.trigger.name] ?? 3)
            .compareTo(order[b.trigger.name] ?? 3);
        if (cmp != 0) return cmp;
        return a.delayMs.compareTo(b.delayMs);
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Text('Animations',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  selectedElementId == null
                      ? 'Select an element to animate it'
                      : 'Animate: $selectedLabel',
                  style:
                      TextStyle(fontSize: 11.5, color: Colors.grey.shade400),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              PopupMenuButton<AnimationTrigger>(
                tooltip: 'Add animation',
                enabled: selectedElementId != null,
                icon: const Icon(Icons.add, size: 18),
                onSelected: onAddAnimation,
                itemBuilder: (_) => [
                  ...AnimationTrigger.values.map(
                    (t) => PopupMenuItem(value: t, child: Text(t.label)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 12),
        Expanded(
          child: anims.isEmpty
              ? Center(
                  child: Text('No animations on this slide',
                      style: TextStyle(color: Colors.grey.shade500)))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  itemCount: anims.length,
                  itemBuilder: (context, i) =>
                      _animCard(context, anims[i], i),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: OutlinedButton.icon(
            onPressed: onOpenCurveEditor,
            icon: const Icon(Icons.timeline, size: 16),
            label: const Text('Curves'),
          ),
        ),
      ],
    );
  }

  Widget _animCard(BuildContext context, ElementAnimation anim, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 8),
      decoration: BoxDecoration(
        color: Colors.grey[850],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.play_arrow, size: 14, color: Colors.blueAccent),
              const SizedBox(width: 4),
              Expanded(
                child: Text('#${index + 1}  ${_targetLabel(anim)}',
                    style: const TextStyle(fontSize: 12),
                    overflow: TextOverflow.ellipsis),
              ),
              _iconBtn(Icons.delete_outline, 'Remove', () => onDelete(anim.id)),
            ],
          ),
          DropdownButton<AnimationTrigger>(
            value: anim.trigger,
            isDense: true,
            underline: const SizedBox.shrink(),
            style: const TextStyle(fontSize: 11.5, color: Colors.white),
            items: AnimationTrigger.values
                .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                .toList(),
            onChanged: (t) => t == null ? null : onTriggerChanged(anim.id, t),
          ),
          _easingRow(anim),
          Row(
            children: [
              _numBox('Delay', anim.delayMs, (v) => onTimingChanged(anim.id, v, anim.durationMs)),
              const SizedBox(width: 6),
              _numBox('Length', anim.durationMs, (v) => onTimingChanged(anim.id, anim.delayMs, v)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _easingRow(ElementAnimation anim) {
    final segments = anim.tracks.isEmpty
        ? <String>{}
        : anim.tracks.first.keyframes.length > 1
            ? anim.tracks.first.keyframes.skip(1).map((k) => k.easingId).toSet()
            : <String>{'linear'};
    final current = segments.length == 1 ? segments.first : 'mixed';
    return Row(
      children: [
        Text('Easing',
            style: TextStyle(fontSize: 9.5, color: Colors.grey.shade500)),
        const SizedBox(width: 6),
        Expanded(
          child: DropdownButton<String>(
            value: current,
            isDense: true,
            underline: const SizedBox.shrink(),
            style: const TextStyle(fontSize: 11.5, color: Colors.white),
            items: [
              DropdownMenuItem(
                  value: current, child: Text(current, style: const TextStyle(fontSize: 11.5))),
              ...kBuiltInCurves.map((c) => DropdownMenuItem(
                  value: c.id, child: Text(c.name, style: const TextStyle(fontSize: 11.5)))),
              ...customCurves.map((c) => DropdownMenuItem(
                  value: c.id, child: Text(c.name, style: const TextStyle(fontSize: 11.5)))),
            ],
            onChanged: (id) {
              if (id == null || id == current || id == 'mixed') return;
              onEasingChanged(anim.id, id);
            },
          ),
        ),
      ],
    );
  }

  String _targetLabel(ElementAnimation anim) {
    final el = slide?.elements.where((e) => e.id == anim.targetElementId);
    if (el == null || el.isEmpty) return '(missing element)';
    return el.first.runtimeType.toString().replaceAll('Element', '');
  }

  Widget _iconBtn(IconData icon, String tip, VoidCallback onTap) => IconButton(
        icon: Icon(icon, size: 15, color: Colors.white54),
        tooltip: tip,
        visualDensity: VisualDensity.compact,
        onPressed: onTap,
      );

  Widget _numBox(String label, int value, ValueChanged<int> onChanged) {
    final controller = TextEditingController(text: '$value');
    controller.selection =
        TextSelection(baseOffset: 0, extentOffset: '$value'.length);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(fontSize: 9.5, color: Colors.grey.shade500)),
          SizedBox(
            height: 26,
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              textAlignVertical: TextAlignVertical.center,
              style: const TextStyle(fontSize: 12),
              decoration: const InputDecoration(
                isDense: true,
                suffixText: 'ms',
                suffixStyle: TextStyle(fontSize: 9),
                contentPadding: EdgeInsets.symmetric(horizontal: 6),
              ),
              onSubmitted: (s) {
                final v = int.tryParse(s);
                if (v != null && v >= 0) onChanged(v);
              },
            ),
          ),
        ],
      ),
    );
  }
}

