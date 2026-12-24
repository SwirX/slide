import 'package:flutter/foundation.dart';

/// Controls whether editor chrome (selection boxes, handles, guides) paints.
///
/// Exists so a thumbnail capture can suppress chrome without touching the
/// selection model. The previous approach cleared `_selectedElementIds`, waited
/// 220ms, shot the frame, then restored the selection: three whole-page rebuilds
/// and a visible flicker on every autosave-triggered capture.
///
/// A [ValueNotifier] rather than page state so only the chrome widgets listening
/// to it rebuild. Toggling it costs two rebuilds of a handful of small widgets
/// instead of two rebuilds of the entire editor.
class ChromeVisibility extends ValueNotifier<bool> {
  ChromeVisibility() : super(true);

  /// Runs [action] with chrome suppressed, restoring it afterwards.
  ///
  /// Restores in a `finally` so a throwing capture cannot leave the editor
  /// permanently without selection handles.
  Future<T> suppressDuring<T>(Future<T> Function() action) async {
    final previous = value;
    value = false;
    try {
      return await action();
    } finally {
      value = previous;
    }
  }
}
