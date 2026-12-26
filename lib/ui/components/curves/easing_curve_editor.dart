import 'package:flutter/material.dart';
import 'package:slide/document/models/easing/easing_curve.dart';
import 'package:slide/ui/components/curves/bezier_curve_editor.dart';
import 'package:slide/ui/components/curves/spring_curve_editor.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/theme/design_v2.dart';

/// Full easing editor: mode switch, editor, presets, and a motion preview.
///
/// Two modes rather than one, because bezier and spring are genuinely different
/// systems. A cubic bezier crosses its target at most once, so bounce and
/// elastic motion are not expressible in it at any control-point placement;
/// forcing them into one editor is what makes bounce feel broken in most tools.
class EasingCurveEditor extends StatefulWidget {
  const EasingCurveEditor({
    super.key,
    required this.curve,
    required this.onChanged,
  });

  final EasingCurve curve;
  final ValueChanged<EasingCurve> onChanged;

  @override
  State<EasingCurveEditor> createState() => _EasingCurveEditorState();
}

class _EasingCurveEditorState extends State<EasingCurveEditor> {
  /// Retained per mode so switching to spring and back does not discard the
  /// bezier the user had shaped.
  late BezierCurve _bezierDraft;
  late SpringCurve _springDraft;

  @override
  void initState() {
    super.initState();
    _bezierDraft = switch (widget.curve) {
      BezierEasing(:final curve) => curve,
      SpringEasing() => BezierCurve.ease,
    };
    _springDraft = switch (widget.curve) {
      SpringEasing(:final curve) => curve,
      BezierEasing() => SpringCurve.gentle,
    };
  }

  @override
  void didUpdateWidget(EasingCurveEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Keep the drafts current when the parent replaces the curve, which is what
    // a preset tap does.
    switch (widget.curve) {
      case BezierEasing(:final curve):
        _bezierDraft = curve;
      case SpringEasing(:final curve):
        _springDraft = curve;
    }
  }

  bool get _isSpring => widget.curve is SpringEasing;

  void _switchMode(bool spring) {
    widget.onChanged(
      spring ? SpringEasing(_springDraft) : BezierEasing(_bezierDraft),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: SegmentedChoice<bool>(
                value: _isSpring,
                semanticGroupLabel: 'Easing kind',
                options: const [(false, 'Bezier'), (true, 'Spring')],
                onChanged: _switchMode,
              ),
            ),
            const SizedBox(width: 10),
            if (!_isSpring)
              _CssReadout(curve: _bezierDraft, onParsed: (parsed) {
                _bezierDraft = parsed;
                widget.onChanged(BezierEasing(parsed));
              }),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _isSpring
                  ? SpringCurveEditor(
                      curve: _springDraft,
                      onChanged: (spring) {
                        _springDraft = spring;
                        widget.onChanged(SpringEasing(spring));
                      },
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        BezierCurveEditor(
                          curve: _bezierDraft,
                          onChanged: (bezier) {
                            _bezierDraft = bezier;
                            widget.onChanged(BezierEasing(bezier));
                          },
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _bezierDraft.overshoots
                              ? 'Overshoots its target, then settles.'
                              : 'Drag either knob. Hold Shift to snap.',
                          style: Ds2.rowHint,
                        ),
                      ],
                    ),
            ),
            const SizedBox(width: 16),
            CurvePresetGrid(
              selected: widget.curve,
              onSelected: widget.onChanged,
            ),
          ],
        ),
        const SizedBox(height: 16),
        MotionPreviewStrip(curve: widget.curve),
      ],
    );
  }
}

/// Editable CSS readout, so a curve can be pasted in or copied out.
class _CssReadout extends StatefulWidget {
  const _CssReadout({required this.curve, required this.onParsed});

  final BezierCurve curve;
  final ValueChanged<BezierCurve> onParsed;

  @override
  State<_CssReadout> createState() => _CssReadoutState();
}

class _CssReadoutState extends State<_CssReadout> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.curve.toCssString());
  final FocusNode _focusNode = FocusNode();
  bool _invalid = false;

  @override
  void didUpdateWidget(_CssReadout oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Do not fight the user mid-edit; only mirror external changes.
    if (!_focusNode.hasFocus && widget.curve != oldWidget.curve) {
      _controller.text = widget.curve.toCssString();
      _invalid = false;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _commit(String value) {
    final parsed = BezierCurve.tryParseCss(value);
    if (parsed == null) {
      setState(() => _invalid = true);
      return;
    }
    setState(() => _invalid = false);
    widget.onParsed(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 210,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: Ds.raised,
              borderRadius: BorderRadius.circular(Ds.rMd),
              border: Border.all(
                color: _invalid ? Ds.danger : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Center(
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                style: Ds2.monoValue.copyWith(fontSize: 10.5),
                cursorColor: Ds.accent,
                cursorWidth: 1.5,
                decoration: const InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                ),
                onSubmitted: _commit,
                onTapOutside: (_) => _commit(_controller.text),
              ),
            ),
          ),
          if (_invalid) ...[
            const SizedBox(height: 3),
            Text(
              'Expected cubic-bezier(a, b, c, d)',
              style: Ds2.rowHint.copyWith(color: Ds.danger, fontSize: 10),
            ),
          ],
        ],
      ),
    );
  }
}

/// Loops a dot along the curve so the timing is felt, not just read.
///
/// A plot shows the shape; only motion shows whether it feels right. Runs a
/// single 1.2s controller regardless of curve kind, so switching modes does not
/// restart the animation and break the comparison.
class MotionPreviewStrip extends StatefulWidget {
  const MotionPreviewStrip({super.key, required this.curve});

  final EasingCurve curve;

  @override
  State<MotionPreviewStrip> createState() => _MotionPreviewStripState();
}

class _MotionPreviewStripState extends State<MotionPreviewStrip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    _controller.repeat(reverse: false, period: const Duration(milliseconds: 1900));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: Ds2.sunken,
        borderRadius: BorderRadius.circular(Ds.rLg + 2),
        border: Border.all(color: Ds.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('PREVIEW', style: Ds.label)),
              Text('1.2 s loop', style: Ds2.rowHint.copyWith(fontSize: 10)),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 26,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    // Hold at the end for the tail of the loop period, so the
                    // settle is visible before it restarts.
                    final raw = (_controller.value * 1900 / 1200).clamp(0.0, 1.0);
                    final eased = widget.curve.transform(raw);
                    final travel = constraints.maxWidth - 26;

                    return Stack(
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 12,
                          child: Container(height: 2, color: Ds.hairline),
                        ),
                        Positioned(
                          left: (eased * travel).clamp(-40.0, travel + 40.0),
                          top: 0,
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: Ds.accent,
                              borderRadius: BorderRadius.circular(Ds.rMd + 2),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
