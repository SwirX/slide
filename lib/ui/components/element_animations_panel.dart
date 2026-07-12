import 'package:flutter/material.dart';

import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/document/models/element.dart' as doc;
import 'package:slide/document/models/animation_presets.dart';
import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/slide.dart';

/// Right-panel view listing the current slide's animations with their
/// triggers and timing, plus an entry point to animate the selection.
class ElementAnimationsPanel extends StatelessWidget {
  final Slide? slide;
  final String? selectedElementId;
  final String selectedLabel;
  final ValueChanged<String> onAddPreset;
  final void Function(String animId, AnimationTrigger trigger) onTriggerChanged;
  final void Function(String animId, int delayMs, int durationMs)
      onTimingChanged;
  final ValueChanged<String> onDelete;
  final List<CurveDef> customCurves;
  final void Function(String animId, String easingId) onEasingChanged;
  final ValueChanged<CurveDef> onCreateCurve;
  final ValueChanged<String> onDeleteCurve;
  final List<doc.Element> nextSlideElements;
  final Map<String, String> morphLinks;
  final void Function(String fromId, String? toId) onSetMorphLink;
  final VoidCallback onOpenCurveEditor;

  const ElementAnimationsPanel({
    super.key,
    required this.slide,
    required this.selectedElementId,
    required this.selectedLabel,
    required this.onAddPreset,
    required this.onTriggerChanged,
    required this.onTimingChanged,
    required this.onDelete,
    this.customCurves = const [],
    this.nextSlideElements = const [],
    this.morphLinks = const {},
    required this.onSetMorphLink,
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
              PopupMenuButton<String>(
                tooltip: 'Add preset animation',
                enabled: selectedElementId != null,
                icon: const Icon(Icons.add, size: 18),
                onSelected: onAddPreset,
                itemBuilder: (_) => [
                  ...kAnimationPresets.map(
                    (p) => PopupMenuItem(
                        value: p.id,
                        child: Text(p.label,
                            style: const TextStyle(fontSize: 12.5))),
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
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onOpenCurveEditor,
                  icon: const Icon(Icons.timeline, size: 16),
                  label: const Text('Curves'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: nextSlideElements.isEmpty
                      ? null
                      : () => _openMorphLinks(context),
                  icon: const Icon(Icons.link, size: 16),
                  label: const Text('Morph'),
                ),
              ),
            ],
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
    final knownIds = {
      ...kBuiltInCurves.map((c) => c.id),
      ...customCurves.map((c) => c.id),
    };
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
              if (!knownIds.contains(current))
                DropdownMenuItem(
                    value: current,
                    child:
                        Text(current, style: const TextStyle(fontSize: 11.5))),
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

  void _openMorphLinks(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => _MorphLinksDialog(
        fromElements: slide?.elements ?? const [],
        toElements: nextSlideElements,
        links: morphLinks,
        onSet: onSetMorphLink,
      ),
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



/// Pairing editor: maps outgoing elements to their morph targets on the next
/// slide; empty selection removes a manual override.
class _MorphLinksDialog extends StatefulWidget {
  final List<doc.Element> fromElements;
  final List<doc.Element> toElements;
  final Map<String, String> links;
  final void Function(String fromId, String? toId) onSet;

  const _MorphLinksDialog({
    required this.fromElements,
    required this.toElements,
    required this.links,
    required this.onSet,
  });

  @override
  State<_MorphLinksDialog> createState() => _MorphLinksDialogState();
}

class _MorphLinksDialogState extends State<_MorphLinksDialog> {
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.grey[900],
      title: const Text('Morph links', style: TextStyle(fontSize: 15)),
      content: SizedBox(
        width: 360,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text('Match elements to morph toward on the next slide.',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
            const SizedBox(height: 8),
            ...widget.fromElements.map((e) => _row(e)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }

  Widget _row(doc.Element e) {
    final current = widget.links[e.id];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              '${e.name ?? e.type.name} (${e.id.substring(0, 6)})',
              style: const TextStyle(fontSize: 12),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: DropdownButton<String?>(
              value: current,
              isDense: true,
              underline: const SizedBox.shrink(),
              style: const TextStyle(fontSize: 11.5, color: Colors.white),
              items: [
                const DropdownMenuItem(value: null, child: Text('(auto by id)')),
                ...widget.toElements.map((t) => DropdownMenuItem(
                      value: t.id,
                      child: Text('${t.name ?? t.type.name} (${t.id.substring(0, 6)})',
                          style: const TextStyle(fontSize: 11.5)),
                    )),
              ],
              onChanged: (id) {
                setState(() => widget.onSet(e.id, id));
              },
            ),
          ),
        ],
      ),
    );
  }
}
