import 'package:flutter/material.dart' hide Element;

import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/ui/components/right_inspector/design_tab.dart';
import 'package:slide/ui/theme/design.dart';

/// The "Slide" tab: canvas color, morph transition into the next slide,
/// custom easing curves and slide-wide animation maintenance.
class SlideTab extends StatelessWidget {
  final Slide? slide;
  final List<Element> nextSlideElements;
  final Map<String, String> morphLinks;
  final ValueChanged<String>? onSlideBackgroundChanged;
  final ValueChanged<bool>? onMorphTransitionChanged;
  final ValueChanged<int>? onMorphDurationChanged;
  final void Function(String fromId, String? toId)? onSetMorphLink;
  final ValueChanged<String>? onNotesChanged;
  final VoidCallback? onOpenCurveManager;
  final VoidCallback? onClearAnimations;

  const SlideTab({
    super.key,
    required this.slide,
    required this.nextSlideElements,
    required this.morphLinks,
    this.onSlideBackgroundChanged,
    this.onMorphTransitionChanged,
    this.onMorphDurationChanged,
    this.onSetMorphLink,
    this.onNotesChanged,
    this.onOpenCurveManager,
    this.onClearAnimations,
  });

  static const List<String> _palette = [
    '#FFFFFF', '#F5F5F5', '#FFD54F', '#A5D6A7', '#90CAF9',
    '#CE93D8', '#EF9A9A', '#37474F', '#111111',
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader('Canvas'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ColorRow(
                  label: 'COLOR',
                  colorHex: slide?.backgroundColorHex ?? '#FFFFFF',
                  onChanged: (hex) => onSlideBackgroundChanged?.call(hex),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final hex in _palette)
                      _Swatch(
                        hex: hex,
                        selected:
                            hex.toUpperCase() == (slide?.backgroundColorHex ?? '').toUpperCase(),
                        onTap: () => onSlideBackgroundChanged?.call(hex),
                      ),
                  ],
                ),
              ],
            ),
          ),

          if (nextSlideElements.isNotEmpty) ...[
            SectionHeader('Morph to next slide'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Blend matching elements',
                          style: Ds.valueDim,
                        ),
                      ),
                      DsSwitch(
                        value: slide?.morphTransition ?? false,
                        onChanged: (v) => onMorphTransitionChanged?.call(v),
                      ),
                    ],
                  ),
                  if (slide?.morphTransition ?? false) ...[
                    const SizedBox(height: 8),
                    PropertyRow(
                      label: 'DURATION',
                      child: NumberField(
                        suffix: 'ms',
                        min: 100,
                        max: 5000,
                        value: (slide?.morphDurationMs ?? 450).toDouble(),
                        onChanged: (v) =>
                            onMorphDurationChanged?.call(v.round()),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FlatActionButton(
                      label: 'Pair elements…',
                      icon: Icons.link_rounded,
                      onTap: () => _openLinks(context),
                    ),
                  ],
                ],
              ),
            ),
          ],

          SectionHeader('Motion'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FlatActionButton(
                  label: 'Manage easing curves…',
                  icon: Icons.timeline_rounded,
                  onTap: onOpenCurveManager,
                ),
                const SizedBox(height: 6),
                FlatActionButton(
                  label: slide?.animations.isEmpty ?? true
                      ? 'No animations to clear'
                      : 'Clear ${slide!.animations.length} animation(s)',
                  icon: Icons.clear_all_rounded,
                  danger: true,
                  onTap: slide?.animations.isEmpty ?? true
                      ? null
                      : onClearAnimations,
                ),
              ],
            ),
          ),

          SectionHeader('Speaker notes'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _NotesField(
              initial: slide?.notes ?? '',
              onChanged: (v) => onNotesChanged?.call(v),
            ),
          ),
        ],
      ),
    );
  }

  void _openLinks(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => _MorphLinksPanel(
        fromElements: slide?.elements ?? const [],
        toElements: nextSlideElements,
        links: morphLinks,
        onSet: onSetMorphLink,
      ),
    );
  }
}

/// Multiline notes editor; commits per keystroke through the debounced
/// mutate so the presenter view always shows current text.
class _NotesField extends StatefulWidget {
  final String initial;
  final ValueChanged<String> onChanged;

  const _NotesField({required this.initial, required this.onChanged});

  @override
  State<_NotesField> createState() => _NotesFieldState();
}

class _NotesFieldState extends State<_NotesField> {
  late final TextEditingController _c =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: Ds.bg,
        borderRadius: BorderRadius.circular(Ds.rSm),
        border: Border.all(color: Ds.hairline),
      ),
      child: TextField(
        controller: _c,
        maxLines: 5,
        minLines: 3,
        style: TextStyle(fontFamily: Ds.family, fontSize: 12, height: 1.4,
            color: Ds.textPrimary),
        decoration: InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          hintText: 'Visible only in presenter view…',
          hintStyle: TextStyle(fontFamily: Ds.family, fontSize: 12,
              color: Ds.textTertiary),
        ),
        onChanged: widget.onChanged,
      ),
    );
  }
}

class _Swatch extends StatefulWidget {
  final String hex;
  final bool selected;
  final VoidCallback onTap;

  const _Swatch({
    required this.hex,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_Swatch> createState() => _SwatchState();
}

class _SwatchState extends State<_Swatch> {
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
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: parseHexColor(widget.hex),
            shape: BoxShape.circle,
            border: Border.all(
              color: widget.selected
                  ? Ds.accent
                  : _hover
                      ? Colors.white54
                      : Ds.hairline,
              width: widget.selected ? 2 : 1,
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- morph links

class _MorphLinksPanel extends StatefulWidget {
  final List<Element> fromElements;
  final List<Element> toElements;
  final Map<String, String> links;
  final void Function(String fromId, String? toId)? onSet;

  const _MorphLinksPanel({
    required this.fromElements,
    required this.toElements,
    required this.links,
    required this.onSet,
  });

  @override
  State<_MorphLinksPanel> createState() => _MorphLinksPanelState();
}

class _MorphLinksPanelState extends State<_MorphLinksPanel> {
  /// Working copy: the dialog must re-render on every pick, otherwise the
  /// dropdowns keep showing the value from when it opened.
  late final Map<String, String> _links = Map.of(widget.links);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 420,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Ds.panel,
          borderRadius: BorderRadius.circular(Ds.rLg),
          border: Border.all(color: Ds.hairline),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Pair elements for the morph', style: Ds.title),
            const SizedBox(height: 4),
            Text(
              'Match each outgoing element with what it should become on '
              'the next slide.',
              style: Ds.tiny.copyWith(color: Ds.textTertiary),
            ),
            const SizedBox(height: 14),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final e in widget.fromElements)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 5,
                              child: Text(
                                '${e.name ?? e.type.name} · ${e.id.substring(0, 6)}',
                                overflow: TextOverflow.ellipsis,
                                style:
                                    Ds.tiny.copyWith(color: Ds.textSecondary),
                              ),
                            ),
                            const Icon(Icons.arrow_forward_rounded,
                                size: 12, color: Ds.textTertiary),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 7,
                              child: SelectField<String?>(
                                dense: true,
                                value: _links[e.id],
                                options: [
                                  (null as String?, '(auto by id)'),
                                  for (final t in widget.toElements)
                                    (
                                      t.id,
                                      '${t.name ?? t.type.name} · ${t.id.substring(0, 6)}'
                                    ),
                                ],
                                onChanged: (id) => setState(() {
                                  if (id == null) {
                                    _links.remove(e.id);
                                  } else {
                                    _links[e.id] = id;
                                  }
                                  widget.onSet?.call(e.id, id);
                                }),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: PrimaryButton(
                  label: 'Done', onTap: () => Navigator.of(context).pop()),
            ),
          ],
        ),
      ),
    );
  }
}
