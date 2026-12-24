import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:slide/core/diagnostics/performance_monitor.dart';
import 'package:slide/core/settings/settings_controller.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/theme/design_v2.dart';

/// Owns the shared [PerformanceMonitor].
///
/// Sampling starts only while at least one HUD is switched on, so the timings
/// callback is not registered during normal use.
final performanceMonitorProvider = Provider<PerformanceMonitor>((ref) {
  final monitor = PerformanceMonitor();
  ref.onDispose(monitor.dispose);

  void syncToSettings() {
    final snapshot = ref.read(settingsProvider);
    if (snapshot.showFpsHud || snapshot.showMemoryHud) {
      monitor.start();
    } else {
      monitor.stop();
    }
  }

  ref.listen(
    settingsProvider.select((s) => (s.showFpsHud, s.showMemoryHud)),
    (previous, next) => syncToSettings(),
    fireImmediately: true,
  );

  return monitor;
});

/// Frame-time and memory readout pinned over the canvas.
///
/// Renders nothing at all when both overlays are off, so the widget costs one
/// boolean read per settings change rather than a subtree.
class DiagnosticsHud extends ConsumerWidget {
  const DiagnosticsHud({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showFps = ref.watch(settingsProvider.select((s) => s.showFpsHud));
    final showMemory =
        ref.watch(settingsProvider.select((s) => s.showMemoryHud));

    if (!showFps && !showMemory) return const SizedBox.shrink();

    final monitor = ref.watch(performanceMonitorProvider);

    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Align(
          alignment: Alignment.topRight,
          child: AnimatedBuilder(
            animation: monitor,
            builder: (context, _) => _HudPanel(
              monitor: monitor,
              showFps: showFps,
              showMemory: showMemory,
            ),
          ),
        ),
      ),
    );
  }
}

class _HudPanel extends StatelessWidget {
  const _HudPanel({
    required this.monitor,
    required this.showFps,
    required this.showMemory,
  });

  final PerformanceMonitor monitor;
  final bool showFps;
  final bool showMemory;

  /// Colour by how far the frame time is from the 60 Hz budget, so a glance is
  /// enough. The text always states the number too, so the reading never
  /// depends on colour alone.
  static Color _frameTint(double frameMs) {
    if (frameMs <= 0) return Ds.textTertiary;
    if (frameMs <= 18) return Ds2.positive;
    if (frameMs <= 33) return Ds2.caution;
    return Ds.danger;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
      decoration: BoxDecoration(
        color: const Color(0xE6101014),
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: Ds.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showFps) ...[
            Row(
              children: [
                Text(
                  monitor.averageFps.toStringAsFixed(0),
                  style: TextStyle(
                    fontFamily: Ds.family,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: _frameTint(monitor.averageFrameMs),
                  ),
                ),
                const SizedBox(width: 4),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('fps', style: Ds2.rowHint.copyWith(fontSize: 10)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _FrameSparkline(samples: monitor.samples),
            const SizedBox(height: 6),
            _MetricRow(
              label: 'frame',
              value: '${monitor.averageFrameMs.toStringAsFixed(1)} ms',
            ),
            _MetricRow(
              label: 'p95',
              value: '${monitor.p95FrameMs.toStringAsFixed(1)} ms',
            ),
            _MetricRow(
              label: 'jank',
              value: '${monitor.jankPercentage.toStringAsFixed(1)}%',
            ),
          ],
          if (showFps && showMemory)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 7),
              child: Hairline(),
            ),
          if (showMemory) ...[
            _MetricRow(
              label: 'rss',
              value: monitor.rssBytes == 0
                  ? 'unavailable'
                  : formatByteSize(monitor.rssBytes),
            ),
            _MetricRow(
              label: 'images',
              value: formatByteSize(monitor.imageCacheBytes),
            ),
            _MetricRow(
              label: 'cached',
              value: '${monitor.imageCacheCount}',
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 46,
            child: Text(label, style: Ds2.rowHint.copyWith(fontSize: 10)),
          ),
          Text(value, style: Ds2.monoValue.copyWith(fontSize: 10.5)),
        ],
      ),
    );
  }
}

/// Frame-time sparkline.
///
/// A custom painter rather than a chart widget: this repaints four times a
/// second while visible, and a diagnostic overlay must not be the reason the
/// numbers it reports look worse.
class _FrameSparkline extends StatelessWidget {
  const _FrameSparkline({required this.samples});

  final List<double> samples;

  static const double _width = 132;
  static const double _height = 26;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _width,
      height: _height,
      child: CustomPaint(painter: _SparklinePainter(samples: samples)),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({required this.samples});

  final List<double> samples;

  /// Fixed ceiling so the graph does not silently rescale and make a bad run
  /// look identical to a good one. 50ms is three dropped frames at 60 Hz.
  static const double ceilingMs = 50;

  @override
  void paint(Canvas canvas, Size size) {
    final budgetY = size.height - (16.7 / ceilingMs) * size.height;
    canvas.drawLine(
      Offset(0, budgetY),
      Offset(size.width, budgetY),
      Paint()
        ..color = Ds.hairline
        ..strokeWidth = 1,
    );

    if (samples.length < 2) return;

    final stride = size.width / (samples.length - 1);
    final path = Path();
    for (var index = 0; index < samples.length; index++) {
      final clamped = samples[index].clamp(0.0, ceilingMs);
      final x = index * stride;
      final y = size.height - (clamped / ceilingMs) * size.height;
      if (index == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = Ds.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SparklinePainter oldDelegate) =>
      !identical(oldDelegate.samples, samples);
}
