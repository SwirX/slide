/// Startup timing emitted on stdout for `tool/bench.sh` to parse.
///
/// A stopwatch started at the top of `main` is the earliest point Dart code can
/// observe, so the reported figure excludes process exec and dynamic linking.
/// The benchmark script also measures outer wall time, and the gap between the
/// two numbers is the native startup cost.
class StartupTrace {
  const StartupTrace._();

  static const String firstFramePrefix = 'slide.startup.first_frame_ms=';

  static final Stopwatch _sinceMain = Stopwatch();

  static void markProcessStart() {
    if (!_sinceMain.isRunning) _sinceMain.start();
  }

  static int get elapsedMs => _sinceMain.elapsedMilliseconds;

  static String firstFrameLine() => '$firstFramePrefix$elapsedMs';
}
