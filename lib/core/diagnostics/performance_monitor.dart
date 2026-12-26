import 'dart:collection';
import 'dart:io';
import 'dart:ui' show FramePhase;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show PaintingBinding;
import 'package:flutter/scheduler.dart';

/// Rolling frame-timing and memory sampler behind the editor HUD.
///
/// Registered as a `SchedulerBinding` timings callback rather than a per-frame
/// ticker: the engine already reports build and raster durations for every
/// frame it produced, so this costs no extra work and, unlike a ticker, cannot
/// itself become the thing keeping the app awake.
///
/// Notifies at most once per [publishInterval] regardless of frame rate, so a
/// 120 Hz display does not force 120 HUD rebuilds per second.
class PerformanceMonitor extends ChangeNotifier {
  PerformanceMonitor({
    this.sampleWindow = 90,
    this.publishInterval = const Duration(milliseconds: 250),
  });

  /// Frames retained for the average and the sparkline. 90 is roughly 1.5s at
  /// 60 Hz: long enough to smooth a stutter, short enough to still show one.
  final int sampleWindow;

  final Duration publishInterval;

  final Queue<double> _frameMillis = Queue<double>();

  double _lastFrameMs = 0;
  double _worstFrameMs = 0;
  int _jankFrames = 0;
  int _totalFrames = 0;
  Duration _lastPublish = Duration.zero;
  bool _listening = false;

  int _rssBytes = 0;
  int _imageCacheBytes = 0;
  int _imageCacheCount = 0;
  Duration _lastMemorySample = Duration.zero;

  /// A frame slower than this is counted as jank. 16.7ms is the 60 Hz budget;
  /// the threshold sits slightly above it so a frame that merely grazes the
  /// deadline is not reported as a dropped one.
  static const double jankThresholdMs = 18.0;

  /// Memory is read from the OS, which is comparatively expensive, so it is
  /// sampled far less often than frame timings.
  static const Duration memorySampleInterval = Duration(milliseconds: 900);

  double get lastFrameMs => _lastFrameMs;

  double get worstFrameMs => _worstFrameMs;

  int get jankFrames => _jankFrames;

  int get totalFrames => _totalFrames;

  /// Resident set size in bytes, or 0 where the platform does not report it.
  int get rssBytes => _rssBytes;

  int get imageCacheBytes => _imageCacheBytes;

  int get imageCacheCount => _imageCacheCount;

  /// Frame durations oldest-first, for the sparkline.
  List<double> get samples => List.unmodifiable(_frameMillis);

  double get averageFrameMs {
    if (_frameMillis.isEmpty) return 0;
    var total = 0.0;
    for (final value in _frameMillis) {
      total += value;
    }
    return total / _frameMillis.length;
  }

  /// Frames per second implied by the rolling average.
  double get averageFps {
    final average = averageFrameMs;
    return average <= 0 ? 0 : 1000 / average;
  }

  /// 95th percentile frame time, which is what a user actually perceives as
  /// smoothness; a mean hides the occasional 40ms frame that reads as a hitch.
  double get p95FrameMs {
    if (_frameMillis.isEmpty) return 0;
    final sorted = _frameMillis.toList()..sort();
    final index = ((sorted.length - 1) * 0.95).round();
    return sorted[index];
  }

  double get jankPercentage =>
      _totalFrames == 0 ? 0 : (_jankFrames / _totalFrames) * 100;

  void start() {
    if (_listening) return;
    _listening = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  void stop() {
    if (!_listening) return;
    _listening = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  void reset() {
    _frameMillis.clear();
    _lastFrameMs = 0;
    _worstFrameMs = 0;
    _jankFrames = 0;
    _totalFrames = 0;
    notifyListeners();
  }

  void _onTimings(List<FrameTiming> timings) {
    if (timings.isEmpty) return;

    for (final timing in timings) {
      // Build plus raster is the frame's real cost; either one alone
      // under-reports a frame that was cheap to build and expensive to paint.
      final millis = (timing.buildDuration + timing.rasterDuration)
              .inMicroseconds /
          1000.0;

      _lastFrameMs = millis;
      _totalFrames++;
      if (millis > _worstFrameMs) _worstFrameMs = millis;
      if (millis > jankThresholdMs) _jankFrames++;

      _frameMillis.addLast(millis);
      if (_frameMillis.length > sampleWindow) _frameMillis.removeFirst();
    }

    final now = timings.last.timestampInMicroseconds(FramePhase.rasterFinish);
    final elapsed = Duration(microseconds: now) - _lastPublish;
    if (elapsed < publishInterval) return;
    _lastPublish = Duration(microseconds: now);

    _sampleMemoryIfDue(Duration(microseconds: now));
    notifyListeners();
  }

  void _sampleMemoryIfDue(Duration now) {
    if (now - _lastMemorySample < memorySampleInterval) return;
    _lastMemorySample = now;

    final cache = PaintingBinding.instance.imageCache;
    _imageCacheBytes = cache.currentSizeBytes;
    _imageCacheCount = cache.currentSize;
    _rssBytes = _readResidentSetSize();
  }

  /// Reads RSS without spawning a process.
  ///
  /// `ProcessInfo.currentRss` is the portable path. On Linux it is backed by
  /// `/proc/self/statm`, which is a single cheap read; on platforms that do not
  /// implement it the getter throws and memory is reported as unavailable
  /// rather than guessed.
  static int _readResidentSetSize() {
    try {
      return ProcessInfo.currentRss;
    } on UnsupportedError {
      return 0;
    } on Object {
      return 0;
    }
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
