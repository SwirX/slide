import 'package:flutter/material.dart' hide Element;
import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/ui/components/right_inspector/animate_tab.dart';
import 'package:slide/ui/components/right_inspector/design_tab.dart';
import 'package:slide/ui/components/right_inspector/slide_tab.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/theme/design_v2.dart';

enum InspectorSection {
  design,
  animate,
  slide;

  String get label => switch (this) {
        design => 'Design',
        animate => 'Animate',
        slide => 'Slide',
      };

  IconData get icon => switch (this) {
        design => Icons.tune_rounded,
        animate => Icons.animation_rounded,
        slide => Icons.crop_landscape_rounded,
      };

  /// True for the sections that act on a selected element rather than the deck.
  bool get needsSelection => this == design || this == animate;
}

/// The open right inspector: a selection header, a segmented section switch,
/// and one section body at a time.
///
/// The header names what is being edited, which the old panel never did, so a
/// user who selected the wrong element saw only anonymous controls. The section
/// switch is icon-plus-label so the tabs read at the panel's narrow width.
class InspectorPanel extends StatefulWidget {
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

  final Slide? slide;
  final Element? selectedElement;
  final int selectionCount;
  final String selectedLabel;
  final InspectorActions actions;
  final AnimateCallbacks animateCallbacks;
  final List<Element> nextSlideElements;
  final Map<String, String> morphLinks;
  final List<CurveDef> customCurves;
  final ValueChanged<String>? onSlideBackgroundChanged;
  final ValueChanged<bool>? onMorphTransitionChanged;
  final ValueChanged<int>? onMorphDurationChanged;
  final void Function(String fromId, String? toId)? onSetMorphLink;
  final VoidCallback? onOpenCurveManager;
  final VoidCallback? onClearAnimations;
  final ValueChanged<String>? onNotesChanged;
  final VoidCallback? onCollapse;
  final ValueChanged<InspectorSection>? onSectionChanged;

  @override
  State<InspectorPanel> createState() => _InspectorPanelState();
}

class _InspectorPanelState extends State<InspectorPanel> {
  InspectorSection _section = InspectorSection.design;
  int _lastCount = -1;

  @override
  void didUpdateWidget(covariant InspectorPanel old) {
    super.didUpdateWidget(old);
    // Selecting an element pulls the panel off the deck-level Slide tab onto
    // Design, so the properties that just became relevant are already showing.
    if (widget.selectionCount != _lastCount) {
      _lastCount = widget.selectionCount;
      if (widget.selectionCount > 0 && _section == InspectorSection.slide) {
        setState(() => _section = InspectorSection.design);
      }
    }
  }

  void _select(InspectorSection section) {
    if (section == _section) return;
    setState(() => _section = section);
    widget.onSectionChanged?.call(section);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InspectorHeader(
          section: _section,
          selectionCount: widget.selectionCount,
          selectedLabel: widget.selectedLabel,
          onCollapse: widget.onCollapse,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
          child: _SectionSwitch(active: _section, onChanged: _select),
        ),
        const Hairline(),
        Expanded(
          child: AnimatedSwitcher(
            duration: Motion.sectionSwap,
            switchInCurve: Motion.enter,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.02, 0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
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

class _InspectorHeader extends StatelessWidget {
  const _InspectorHeader({
    required this.section,
    required this.selectionCount,
    required this.selectedLabel,
    required this.onCollapse,
  });

  final InspectorSection section;
  final int selectionCount;
  final String selectedLabel;
  final VoidCallback? onCollapse;

  /// One line describing the current target, so the panel never shows
  /// controls without saying what they act on.
  String get _subject {
    if (!section.needsSelection) return 'This slide';
    return switch (selectionCount) {
      0 => 'No selection',
      1 => selectedLabel,
      _ => '$selectionCount selected',
    };
  }

  IconData get _subjectIcon {
    if (!section.needsSelection) return Icons.crop_landscape_rounded;
    return selectionCount == 0
        ? Icons.highlight_alt_rounded
        : Icons.check_circle_outline_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final muted = section.needsSelection && selectionCount == 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
      child: Row(
        children: [
          Icon(
            _subjectIcon,
            size: 14,
            color: muted ? Ds.textTertiary : Ds.accent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _subject,
              overflow: TextOverflow.ellipsis,
              style: Ds2.rowLabel.copyWith(
                fontWeight: FontWeight.w600,
                color: muted ? Ds.textTertiary : Ds.textPrimary,
              ),
            ),
          ),
          GhostIconButton(
            icon: Icons.keyboard_double_arrow_right_rounded,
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

/// Icon-and-label segmented control for the three sections.
class _SectionSwitch extends StatelessWidget {
  const _SectionSwitch({required this.active, required this.onChanged});

  final InspectorSection active;
  final ValueChanged<InspectorSection> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Ds2.sunken,
        borderRadius: BorderRadius.circular(Ds.rMd + 2),
        border: Border.all(color: Ds.hairline),
      ),
      child: Row(
        children: [
          for (final section in InspectorSection.values)
            Expanded(
              child: StatefulSurface(
                onTap: () => onChanged(section),
                selected: section == active,
                semanticLabel: section.label,
                selectedColor: Ds.raised,
                borderRadius: BorderRadius.circular(Ds.rMd),
                pressScale: 1,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      section.icon,
                      size: 13,
                      color: section == active ? Ds.accent : Ds.textTertiary,
                    ),
                    const SizedBox(width: 5),
                    // Flexible so the three segments never overflow the panel's
                    // narrow width; the label ellipsises before the row breaks.
                    Flexible(
                      child: Text(
                        section.label,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: TextStyle(
                          fontFamily: Ds.family,
                          fontSize: 11,
                          fontWeight: section == active
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: section == active
                              ? Ds.textPrimary
                              : Ds.textTertiary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The collapsed inspector: a rail whose buttons expand straight to a section.
class InspectorRail extends StatelessWidget {
  const InspectorRail({
    super.key,
    required this.onExpand,
    this.onExpandToSection,
    this.hasSelection = false,
  });

  final VoidCallback onExpand;

  /// Expands the panel and jumps to a section. Null falls back to [onExpand].
  final ValueChanged<InspectorSection>? onExpandToSection;

  /// Dots the Design and Animate buttons so the rail signals that something is
  /// selected to act on.
  final bool hasSelection;

  void _open(InspectorSection section) {
    if (onExpandToSection != null) {
      onExpandToSection!(section);
    } else {
      onExpand();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 8),
        GhostIconButton(
          icon: Icons.keyboard_double_arrow_left_rounded,
          tooltip: 'Expand panel',
          size: 28,
          iconSize: 15,
          onTap: onExpand,
        ),
        const SizedBox(height: 6),
        const Hairline(),
        const SizedBox(height: 10),
        for (final section in InspectorSection.values) ...[
          _RailTab(
            section: section,
            showDot: hasSelection && section.needsSelection,
            onTap: () => _open(section),
          ),
          const SizedBox(height: 6),
        ],
      ],
    );
  }
}

class _RailTab extends StatelessWidget {
  const _RailTab({
    required this.section,
    required this.showDot,
    required this.onTap,
  });

  final InspectorSection section;
  final bool showDot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: section.label,
      child: StatefulSurface(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Ds.rMd),
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(section.icon, size: 17, color: Ds.textSecondary),
            if (showDot)
              Positioned(
                right: -3,
                top: -3,
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Ds.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
