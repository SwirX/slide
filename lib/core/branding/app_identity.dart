import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:window_manager/window_manager.dart';

/// Application identity strings and the window icon.
///
/// Centralised so the title bar, the About panel and the window manager cannot
/// drift apart, and so version reporting has one source.
class AppIdentity {
  const AppIdentity._();

  static const String name = 'Slide';

  static const String tagline =
      'Presentation editor with keyframe animations and morph transitions';

  static const String author = 'SwirX';

  static const String applicationId = 'dev.alibks.slide';

  /// Kept in step with `pubspec.yaml`; `tool/release.dart cut` rewrites both.
  static const String version = '1.1.0';

  static const String accentColorHex = '#5B8DEF';

  static const String plateColorHex = '#111318';

  static const String documentExtension = 'sldeck';

  static const String iconAsset = 'assets/branding/icon.png';

  static const List<int> iconAssetSizes = [32, 64, 128, 256, 512, 1024];

  static String iconAssetFor(int size) => 'assets/branding/icon-$size.png';

  /// Window title: the deck name, a dirty marker, then the file name.
  ///
  /// Built here rather than in the editor so presentation mode and the editor
  /// produce identically shaped titles.
  static String windowTitle({
    String? documentTitle,
    String? fileName,
    bool isDirty = false,
  }) {
    final buffer = StringBuffer(documentTitle?.trim().isNotEmpty == true
        ? documentTitle!.trim()
        : name);
    if (isDirty) buffer.write(' \u2022');
    if (fileName != null && fileName.isNotEmpty) buffer.write(' — $fileName');
    return buffer.toString();
  }
}

/// Applies the branding icon to the OS window.
///
/// Linux and Windows read an icon file from disk at runtime; macOS uses the
/// bundled iconset and needs no call. Failures are swallowed because a missing
/// icon must never keep the app from starting, but they are reported in debug
/// so a broken asset path is visible during development.
class WindowIconService {
  const WindowIconService._();

  /// Resolved once: the lookup walks the bundle directory, and the answer
  /// cannot change while the process lives.
  static String? _cachedIconPath;
  static bool _resolved = false;

  static Future<void> apply() async {
    if (!Platform.isLinux && !Platform.isWindows) return;

    final iconPath = _resolveIconPath();
    if (iconPath == null) {
      assert(() {
        debugPrint('WindowIconService: no icon file found beside the executable');
        return true;
      }());
      return;
    }

    try {
      await windowManager.setIcon(iconPath);
    } on MissingPluginException {
      // Headless test hosts have no window; nothing to decorate.
    } on Object catch (error) {
      assert(() {
        debugPrint('WindowIconService: setIcon failed: $error');
        return true;
      }());
    }
  }

  /// Locates the packaged icon next to the executable.
  ///
  /// A release bundle keeps assets under `data/flutter_assets/`; running from
  /// source has them at the repository root. Both are checked so the window
  /// icon appears in either mode.
  static String? _resolveIconPath() {
    if (_resolved) return _cachedIconPath;
    _resolved = true;

    final executableDir = File(Platform.resolvedExecutable).parent.path;
    final separator = Platform.pathSeparator;

    final candidates = <String>[
      '$executableDir${separator}data${separator}flutter_assets'
          '$separator${AppIdentity.iconAssetFor(256)}',
      '$executableDir$separator${AppIdentity.iconAssetFor(256)}',
      AppIdentity.iconAssetFor(256),
    ];

    for (final candidate in candidates) {
      if (File(candidate).existsSync()) {
        return _cachedIconPath = candidate;
      }
    }
    return _cachedIconPath = null;
  }

  /// Test seam: clears the memoised path so a test can re-run resolution.
  @visibleForTesting
  static void resetCache() {
    _cachedIconPath = null;
    _resolved = false;
  }
}
