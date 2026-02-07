import 'dart:ffi';
import 'dart:io';

/// Wraps the OS cursor around screen edges during drag-scrubbing so a drag
/// never stalls at a display border. Implemented over Xlib via dart:ffi on
/// Linux/X11 sessions; Wayland and other platforms report unavailable and
/// callers degrade gracefully to plain clamped dragging.
class CursorWarpService {
  CursorWarpService._();

  static final CursorWarpService instance = CursorWarpService._();

  Pointer<Void>? _display;
  int? _screenWidth;
  int? _screenHeight;
  void Function(double x, double y)? _warp;
  bool _probed = false;

  /// Screen bounds in pixels when supported, otherwise null.
  ScreenBounds? get screenSize {
    _ensureInit();
    if (_display == null || _screenWidth == null) return null;
    return ScreenBounds(_screenWidth!.toDouble(), _screenHeight!.toDouble());
  }

  /// Teleports the pointer to the given screen coordinates. Returns false
  /// when unsupported.
  bool warpTo(double x, double y) {
    _ensureInit();
    final warp = _warp;
    if (warp == null) return false;
    warp(x, y);
    return true;
  }

  void _ensureInit() {
    if (_probed) return;
    _probed = true;
    // Under Wayland the X server has no say over the pointer position.
    if (!Platform.isLinux ||
        Platform.environment.containsKey('WAYLAND_DISPLAY')) {
      return;
    }
    try {
      final x11 = DynamicLibrary.open('libX11.so.6');
      // XOpenDisplay(NULL): parameter is a char* but NULL is all zeros, so a
      // Void* of null works and avoids needing wide char bindings.
      final openDisplay = x11.lookupFunction<
          Pointer<Void> Function(Pointer<Void>),
          Pointer<Void> Function(Pointer<Void>)>('XOpenDisplay');
      final display = openDisplay(nullptr);
      if (display == nullptr) return;

      // XScreen* handles are opaque pointers for our purposes.
      final defaultScreenOfDisplay = x11.lookupFunction<
          Pointer<Void> Function(Pointer<Void>),
          Pointer<Void> Function(Pointer<Void>)>('XDefaultScreenOfDisplay');
      final rootWindowOfScreen = x11.lookupFunction<
          IntPtr Function(Pointer<Void>, Pointer<Void>),
          int Function(Pointer<Void>, Pointer<Void>)>('XRootWindowOfScreen');
      final widthOfScreen = x11.lookupFunction<
          Int32 Function(Pointer<Void>, Pointer<Void>),
          int Function(Pointer<Void>, Pointer<Void>)>('XWidthOfScreen');
      final heightOfScreen = x11.lookupFunction<
          Int32 Function(Pointer<Void>, Pointer<Void>),
          int Function(Pointer<Void>, Pointer<Void>)>('XHeightOfScreen');
      final warpPointer = x11.lookupFunction<
          Int32 Function(Pointer<Void>, IntPtr, IntPtr, Int32, Int32, Uint32,
              Uint32, Int32, Int32),
          int Function(Pointer<Void>, int, int, int, int, int, int, int,
              int)>('XWarpPointer');
      final flush = x11.lookupFunction<Int32 Function(Pointer<Void>),
          int Function(Pointer<Void>)>('XFlush');

      final screen = defaultScreenOfDisplay(display);
      if (screen == nullptr) return;
      final root = rootWindowOfScreen(display, screen);

      _display = display;
      _screenWidth = widthOfScreen(display, screen);
      _screenHeight = heightOfScreen(display, screen);
      _warp = (x, y) {
        warpPointer(
            display, 0, root, 0, 0, 0, 0, x.round(), y.round());
        flush(display);
      };
    } catch (_) {
      // No usable Xlib (Wayland-only session, other OS): no-op mode.
      _display = null;
      _warp = null;
    }
  }
}

class ScreenBounds {
  final double width;
  final double height;
  const ScreenBounds(this.width, this.height);
}
