import 'package:flutter/material.dart' hide Element;

import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/ui/components/right_inspector/animate_tab.dart';
import 'package:slide/ui/components/right_inspector/design_tab.dart';
import 'package:slide/ui/components/right_inspector/slide_tab.dart';
import 'package:slide/ui/theme/design.dart';

enum InspectorSection { design, animate, slide }

/// Right chrome: text tabs over a shared scroll area, collapse chevron on
/// the far right of the tab strip.
class InspectorPanel extends StatefulWidget {
  final Slide? slide;
  final Element? selectedElement;
  final int selectionCount;
  final String selectedLabel;
  final InspectorActions actions;
  final AnimateCallbacks animateCallbacks;
  final List<Element> nextSlideElements;
  final Map<String, String> morphLinks;

  /// Deck-defined curves for the easing pickers.
  final List<CurveDef> customCurves;
  final ValueChanged<String>? onSlideBackgroundChanged;
  final ValueChanged<bool>? onMorphTransitionChanged;
  final ValueChanged<int>? onMorphDurationChanged;
  final void Function(String fromId, String? toId)? onSetMorphLink;
  final VoidCallback? onOpenCurveManager;
  final VoidCallback? onClearAnimations;
  final ValueChanged<String>? onNotesChanged;
  final VoidCallback? onCollapse;

  /// Fires when the visible section changes so the editor can react (e.g.
  /// opening the timeline from the animate tab).
  final ValueChanged<InspectorSection>? onSectionChanged;

  const InspectorPanel({
    super.key,
    required this.slide,
    required this.selectedElement,
    required this.selectionCount,
    required this.selectedLabel,
    required this.actions,
    required this.animateCallbacks,
    required this.nextSlideElements,
    required this.morphLinks,
    this.customCurves = const [],
    this.onSlideBackgroundChanged,
    this.onMorphTransitionChanged,
    this.onMorphDurationChanged,
    this.onSetMorphLink,
    this.onOpenCurveManager,
    this.onClearAnimations,
    this.onNotesChanged,
    this.onCollapse,
    this.onSectionChanged,
  });

  @override
  State<InspectorPanel> createState() => _InspectorPanelState();
}

class _InspectorPanelState extends State<InspectorPanel> {
  InspectorSection _section = InspectorSection.design;
  int _lastCount = -1;

  @override
  void didUpdateWidget(covariant InspectorPanel old) {
    super.didUpdateWidget(old);
    // Smart landing: selection changes pull the panel to the relevant tab
    // unless the user pinned one by hand in the last few seconds.
    if (widget.selectionCount != _lastCount) {
      _lastCount = widget.selectionCount;
      if (widget.selectionCount > 0 && _section == InspectorSection.slide) {
        setState(() => _section = InspectorSection.design);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: SegmentedTabs<InspectorSection>(
                items: const {
                  InspectorSection.design: 'Design',
                  InspectorSection.animate: 'Animate',
                  InspectorSection.slide: 'Slide',
                },
                active: _section,
                onChanged: (s) {
                  setState(() => _section = s);
                  widget.onSectionChanged?.call(s);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: GhostIconButton(
                icon: Icons.keyboard_double_arrow_up_rounded,
                tooltip: 'Hide panel',
                size: 24,
                iconSize: 13,
                onTap: widget.onCollapse,
              ),
            ),
          ],
        ),
        const Hairline(),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 120),
            child: KeyedSubtree(
              key: ValueKey(_section),
              child: _body(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _body() {
    switch (_section) {
      case InspectorSection.design:
        return DesignTab(
          element: widget.selectedElement,
          selectionCount: widget.selectionCount,
          actions: widget.actions,
        );
      case InspectorSection.animate:
        return AnimateTab(
          slide: widget.slide,
          selectedElementId: widget.selectionCount == 1
              ? widget.selectedElement?.id
              : null,
          selectedLabel: widget.selectedLabel,
          elements: widget.slide?.elements ?? const [],
          customCurves: widget.customCurves,
          callbacks: widget.animateCallbacks,
        );
      case InspectorSection.slide:
        return SlideTab(
          slide: widget.slide,
          nextSlideElements: widget.nextSlideElements,
          morphLinks: widget.morphLinks,
          onSlideBackgroundChanged: widget.onSlideBackgroundChanged,
          onMorphTransitionChanged: widget.onMorphTransitionChanged,
          onMorphDurationChanged: widget.onMorphDurationChanged,
          onSetMorphLink: widget.onSetMorphLink,
          onOpenCurveManager: widget.onOpenCurveManager,
          onClearAnimations: widget.onClearAnimations,
          onNotesChanged: widget.onNotesChanged,
        );
    }
  }
}

// Rail shown when the whole inspector collapses.
class InspectorRail extends StatelessWidget {
  final VoidCallback onExpand;

  const InspectorRail({super.key, required this.onExpand});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 10),
        GhostIconButton(
          icon: Icons.tune_rounded,
          tooltip: 'Show properties',
          active: true,
          onTap: onExpand,
        ),
      ],
    );
  }
}
