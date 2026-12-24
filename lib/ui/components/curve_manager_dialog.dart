import 'package:flutter/material.dart';
import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/document/models/easing/easing_curve.dart';
import 'package:slide/ui/components/curves/bezier_curve_editor.dart';
import 'package:slide/ui/components/curves/easing_curve_editor.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/theme/design_v2.dart';

/// Curve library: the deck's curves on the left, a full editor on the right.
///
/// Replaces the old two-step flow (list dialog, then a separate creator) with
/// one surface, because picking a curve and shaping it are the same task. Every
/// curve in the deck is selectable, and editing one shows its motion
/// immediately.
class CurveManagerDialog extends StatefulWidget {
  const CurveManagerDialog({
    super.key,
    required this.customCurves,
    required this.onCreate,
    required this.onDelete,
    this.onUpdate,
    this.initialSelectionId,
    this.onApply,
  });

  final List<CurveDef> customCurves;
  final ValueChanged<CurveDef> onCreate;
  final ValueChanged<String> onDelete;

  /// Replaces an existing custom curve. Null disables editing of saved curves.
  final ValueChanged<CurveDef>? onUpdate;

  /// Curve to open on, when the dialog was launched from a keyframe.
  final String? initialSelectionId;

  /// Applies the selected curve to whatever opened the dialog, and closes it.
  final ValueChanged<String>? onApply;

  static Future<void> show(
    BuildContext context, {
    required List<CurveDef> customCurves,
    required ValueChanged<CurveDef> onCreate,
    required ValueChanged<String> onDelete,
    ValueChanged<CurveDef>? onUpdate,
    String? initialSelectionId,
    ValueChanged<String>? onApply,
  }) {
    return showGeneralDialog(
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
              begin: const Offset(0, 0.02),
              end: Offset.zero,
            ).animate(eased),
            child: child,
          ),
        );
      },
      pageBuilder: (context, animation, secondary) => Center(
        child: Material(
          color: Colors.transparent,
          child: CurveManagerDialog(
            customCurves: customCurves,
            onCreate: onCreate,
            onDelete: onDelete,
            onUpdate: onUpdate,
            initialSelectionId: initialSelectionId,
            onApply: onApply,
          ),
        ),
      ),
    );
  }

  @override
  State<CurveManagerDialog> createState() => _CurveManagerDialogState();
}

class _CurveManagerDialogState extends State<CurveManagerDialog> {
  /// Id of the curve being viewed, or null while shaping an unsaved one.
  String? _selectedId;

  /// The curve in the editor. Held separately from the library so shaping a
  /// built-in does not mutate it; saving forks a new custom curve instead.
  late EasingCurve _draft;

  /// Name field for a save, seeded from the curve being forked.
  late TextEditingController _nameController;

  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSelectionId == null
        ? null
        : findCurve(widget.initialSelectionId!, extra: widget.customCurves);
    _selectedId = initial?.id ?? kBuiltInCurves.first.id;
    _draft = (initial ?? kBuiltInCurves.first).effectiveEasing;
    _nameController = TextEditingController(text: _suggestedName());
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  List<CurveDef> get _library => [...kBuiltInCurves, ...widget.customCurves];

  bool get _selectedIsCustom =>
      widget.customCurves.any((curve) => curve.id == _selectedId);

  /// A name that does not collide with an existing curve.
  String _suggestedName() {
    final base = _draft is SpringEasing ? 'Spring' : 'Curve';
    var index = 1;
    while (_library.any((curve) => curve.name == '$base $index')) {
      index++;
    }
    return '$base $index';
  }

  void _select(CurveDef curve) {
    setState(() {
      _selectedId = curve.id;
      _draft = curve.effectiveEasing;
      _dirty = false;
      _nameController.text = _suggestedName();
    });
  }

  void _onDraftChanged(EasingCurve curve) {
    setState(() {
      _draft = curve;
      final selected = _selectedId == null
          ? null
          : findCurve(_selectedId!, extra: widget.customCurves);
      _dirty = selected == null || selected.effectiveEasing != curve;
    });
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    // Editing a saved custom curve updates it in place; shaping a built-in
    // forks, because a built-in must stay what every other deck expects.
    if (_selectedIsCustom && widget.onUpdate != null) {
      final existing =
          widget.customCurves.firstWhere((curve) => curve.id == _selectedId);
      widget.onUpdate!(existing.copyWith(name: name, curve: _draft));
      setState(() => _dirty = false);
      return;
    }

    final created = CurveDef.fromEasing(
      id: 'curve-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
      name: name,
      curve: _draft,
    );
    widget.onCreate(created);
    setState(() {
      _selectedId = created.id;
      _dirty = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 900,
      constraints: const BoxConstraints(maxHeight: 640),
      decoration: BoxDecoration(
        color: Ds.bg,
        borderRadius: BorderRadius.circular(Ds.rLg + 6),
        border: Border.all(color: Ds.hairline),
        boxShadow: const [
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 40,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Ds.rLg + 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _header(),
            const Hairline(),
            Flexible(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _libraryRail(),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                      child: EasingCurveEditor(
                        curve: _draft,
                        onChanged: _onDraftChanged,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Hairline(),
            _footer(),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Easing curves', style: Ds2.sectionTitle),
                const SizedBox(height: 3),
                Text(
                  'Bezier for standard timing, spring for bounce and elastic.',
                  style: Ds2.rowHint,
                ),
              ],
            ),
          ),
          GhostIconButton(
            icon: Icons.close_rounded,
            tooltip: 'Close',
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }

  Widget _libraryRail() {
    return Container(
      width: 210,
      decoration: const BoxDecoration(
        color: Ds2.sunken,
        border: Border(right: BorderSide(color: Ds.hairline)),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Text('BUILT IN', style: Ds.label),
          ),
          for (final curve in kBuiltInCurves)
            _CurveRow(
              curve: curve,
              selected: curve.id == _selectedId,
              onTap: () => _select(curve),
            ),
          if (widget.customCurves.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
              child: Text('THIS DECK', style: Ds.label),
            ),
            for (final curve in widget.customCurves)
              _CurveRow(
                curve: curve,
                selected: curve.id == _selectedId,
                onTap: () => _select(curve),
                onDelete: () {
                  widget.onDelete(curve.id);
                  if (curve.id == _selectedId) {
                    _select(kBuiltInCurves.first);
                  }
                },
              ),
          ],
        ],
      ),
    );
  }

  Widget _footer() {
    final canApply = widget.onApply != null && _selectedId != null && !_dirty;

    return Container(
      color: Ds2.sunken,
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 14),
      child: Row(
        children: [
          SizedBox(
            width: 190,
            child: LineInput(
              initial: _nameController.text,
              controller: _nameController,
              hint: 'Curve name',
              onSubmit: (_) => _save(),
            ),
          ),
          const SizedBox(width: 10),
          FlatActionButton(
            label: _selectedIsCustom && !_dirty
                ? 'Saved'
                : _selectedIsCustom
                    ? 'Update'
                    : 'Save as new',
            icon: Icons.bookmark_outline_rounded,
            expanded: false,
            onTap: _dirty || !_selectedIsCustom ? _save : null,
          ),
          const Spacer(),
          if (_dirty)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text('Unsaved changes', style: Ds2.rowHint),
            ),
          if (widget.onApply != null)
            PrimaryButton(
              label: 'Apply',
              icon: Icons.check_rounded,
              onTap: canApply
                  ? () {
                      widget.onApply!(_selectedId!);
                      Navigator.of(context).maybePop();
                    }
                  : null,
            ),
        ],
      ),
    );
  }
}

class _CurveRow extends StatelessWidget {
  const _CurveRow({
    required this.curve,
    required this.selected,
    required this.onTap,
    this.onDelete,
  });

  final CurveDef curve;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: StatefulSurface(
        onTap: onTap,
        selected: selected,
        semanticLabel: curve.name,
        borderRadius: BorderRadius.circular(Ds.rMd + 1),
        padding: const EdgeInsets.fromLTRB(6, 5, 4, 5),
        child: Row(
          children: [
            CurveThumbnail(
              curve: curve.effectiveEasing,
              size: 24,
              selected: selected,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                curve.name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: Ds.family,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? Ds.textPrimary : Ds.textSecondary,
                ),
              ),
            ),
            if (curve.isSpring)
              Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Tooltip(
                  message: 'Spring',
                  child: Icon(
                    Icons.waves_rounded,
                    size: 12,
                    color: Ds.textTertiary,
                  ),
                ),
              ),
            if (onDelete != null)
              GhostIconButton(
                icon: Icons.delete_outline_rounded,
                tooltip: 'Delete ${curve.name}',
                size: 22,
                iconSize: 13,
                danger: true,
                onTap: onDelete,
              ),
          ],
        ),
      ),
    );
  }
}
