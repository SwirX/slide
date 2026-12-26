import 'package:flutter/material.dart';
import 'package:slide/document/models/easing/easing_curve.dart';
import 'package:slide/ui/components/curves/bezier_curve_editor.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/theme/design_v2.dart';

/// Spring curve editor: three dials plus a live plot.
///
/// A separate editor from the bezier one because a spring is not a bezier and
/// pretending otherwise is what makes bounce impossible in most tools. Stiffness
/// and damping are shown with their perceptual meaning, not their units, and the
/// damping slider marks where oscillation begins.
class SpringCurveEditor extends StatelessWidget {
  const SpringCurveEditor({
    super.key,
    required this.curve,
    required this.onChanged,
    this.plotSize = 220,
  });

  final SpringCurve curve;
  final ValueChanged<SpringCurve> onChanged;
  final double plotSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: plotSize,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Ds2.sunken,
              borderRadius: BorderRadius.circular(Ds.rLg + 2),
              border: Border.all(color: Ds.hairline),
            ),
            child: CustomPaint(
              painter: _SpringPlotPainter(curve: curve),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SegmentedChoice<SpringMode>(
          value: curve.mode,
          semanticGroupLabel: 'Spring behaviour',
          options: [
            for (final mode in SpringMode.values) (mode, mode.label),
          ],
          onChanged: (mode) => onChanged(curve.copyWith(mode: mode)),
        ),
        const SizedBox(height: 6),
        Text(curve.mode.description, style: Ds2.rowHint),
        const SizedBox(height: 12),
        if (curve.mode == SpringMode.bounce)
          _Dial(
            label: 'Bounces',
            value: curve.bounces.toDouble(),
            min: 1,
            max: 8,
            format: (value) => value.round().toString(),
            onChanged: (value) =>
                onChanged(curve.copyWith(bounces: value.round())),
          )
        else ...[
          _Dial(
            label: 'Stiffness',
            hint: 'Higher is faster and tighter.',
            value: curve.stiffness,
            min: 20,
            max: 500,
            format: (value) => value.round().toString(),
            onChanged: (value) => onChanged(curve.copyWith(stiffness: value)),
          ),
          const SizedBox(height: 8),
          _Dial(
            label: 'Damping',
            hint: curve.isUnderdamped
                ? 'Below ${curve.criticalDamping.round()} the motion oscillates.'
                : 'At or above ${curve.criticalDamping.round()} it settles '
                    'without overshoot.',
            value: curve.damping,
            min: 1,
            max: 60,
            format: (value) => value.round().toString(),
            onChanged: (value) => onChanged(curve.copyWith(damping: value)),
          ),
          const SizedBox(height: 8),
          _Dial(
            label: 'Mass',
            hint: 'Heavier starts slower and carries further.',
            value: curve.mass,
            min: 0.2,
            max: 6,
            format: (value) => value.toStringAsFixed(1),
            onChanged: (value) => onChanged(curve.copyWith(mass: value)),
          ),
        ],
      ],
    );
  }
}

class _Dial extends StatelessWidget {
  const _Dial({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.format,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final String? hint;
  final double value;
  final double min;
  final double max;
  final String Function(double) format;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: Ds2.rowLabel)),
            Text(format(value), style: Ds2.monoValue),
          ],
        ),
        if (hint != null) ...[
          const SizedBox(height: 2),
          Text(hint!, style: Ds2.rowHint),
        ],
        MiniSlider(value: value, min: min, max: max, onChanged: onChanged),
      ],
    );
  }
}

class _SpringPlotPainter extends CustomPainter {
  const _SpringPlotPainter({required this.curve});

  final SpringCurve curve;

  /// Samples across the plot. A three-bounce curve has sharp direction changes,
  /// so a coarse sampling shows visible corners.
  static const int samples = 120;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 14.0;
    final plot = Rect.fromLTRB(
      inset,
      inset,
      size.width - inset,
      size.height - inset,
    );

    final values = <double>[
      for (var index = 0; index <= samples; index++)
        curve.transform(index / samples),
    ];

    var minValue = 0.0;
    var maxValue = 1.0;
    for (final value in values) {
      if (value < minValue) minValue = value;
      if (value > maxValue) maxValue = value;
    }
    // Padding so a curve that just touches 1 is not drawn on the target line.
    minValue -= 0.08;
    maxValue += 0.08;
    final range = maxValue - minValue;

    double toY(double value) =>
        plot.bottom - ((value - minValue) / range) * plot.height;

    // Target line at 1: what the property is animating toward.
    final targetY = toY(1);
    canvas.drawLine(
      Offset(plot.left, targetY),
      Offset(plot.right, targetY),
      Paint()
        ..color = Ds2.positive.withValues(alpha: 0.4)
        ..strokeWidth = 1,
    );

    final startY = toY(0);
    canvas.drawLine(
      Offset(plot.left, startY),
      Offset(plot.right, startY),
      Paint()
        ..color = Ds.hairline
        ..strokeWidth = 1,
    );

    final path = Path();
    for (var index = 0; index < values.length; index++) {
      final point = Offset(
        plot.left + (index / samples) * plot.width,
        toY(values[index]),
      );
      if (index == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = Ds.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SpringPlotPainter oldDelegate) =>
      oldDelegate.curve != curve;
}

/// Preset grid beside the editor.
class CurvePresetGrid extends StatelessWidget {
  const CurvePresetGrid({
    super.key,
    required this.selected,
    required this.onSelected,
    this.width = 168,
  });

  final EasingCurve selected;
  final ValueChanged<EasingCurve> onSelected;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final group in CurvePreset.groups) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 6, top: 4),
                child: Text(group.toUpperCase(), style: Ds.label),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in CurvePreset.inGroup(group))
                    _PresetChip(
                      preset: preset,
                      selected: preset.curve == selected,
                      onTap: () => onSelected(preset.curve),
                    ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final CurvePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return StatefulSurface(
      onTap: onTap,
      selected: selected,
      semanticLabel: '${preset.name} easing',
      tooltip: preset.name,
      borderRadius: BorderRadius.circular(Ds.rMd + 1),
      padding: const EdgeInsets.fromLTRB(6, 5, 8, 5),
      baseColor: Ds.raised,
      selectedColor: Ds.accentSoft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CurveThumbnail(curve: preset.curve, size: 22, selected: selected),
          const SizedBox(width: 6),
          Text(
            preset.name,
            style: TextStyle(
              fontFamily: Ds.family,
              fontSize: 11,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? Ds.textPrimary : Ds.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
