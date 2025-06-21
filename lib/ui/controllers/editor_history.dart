import 'dart:convert';

import 'package:slide/document/models/presentation.dart';

/// Snapshot-based undo/redo history for the whole presentation document.
///
/// Consecutive captures sharing the same [coalesceKey] inside the coalescing
/// window replace the top entry, so continuous gestures (slider drags,
/// nudges) collapse into a single undo step.
class EditorHistory {
  final List<String> _snapshots = [];
  int _cursor = -1;
  String? _lastCoalesceKey;
  DateTime _lastCaptureTime = DateTime.now();

  static const int maxEntries = 100;
  static const Duration coalesceWindow = Duration(milliseconds: 800);

  bool get canUndo => _cursor > 0;
  bool get canRedo => _cursor < _snapshots.length - 1;

  void baseline(Presentation presentation) {
    _snapshots.clear();
    _cursor = -1;
    capture(presentation);
  }

  void capture(Presentation presentation, {String? coalesceKey}) {
    final DateTime now = DateTime.now();
    final bool withinWindow =
        now.difference(_lastCaptureTime) < coalesceWindow;
    final bool shouldCoalesce =
        coalesceKey != null && coalesceKey == _lastCoalesceKey && withinWindow;

    if (_snapshots.isEmpty) {
      _snapshots.add(jsonEncode(presentation.toJson()));
      _cursor = 0;
      _lastCoalesceKey = coalesceKey;
      _lastCaptureTime = now;
      return;
    }

    if (shouldCoalesce) {
      _snapshots[_cursor] = jsonEncode(presentation.toJson());
      _lastCaptureTime = now;
      return;
    }

    _snapshots.removeRange(_cursor + 1, _snapshots.length);
    _snapshots.add(jsonEncode(presentation.toJson()));
    if (_snapshots.length > maxEntries) {
      _snapshots.removeAt(0);
    }
    _cursor = _snapshots.length - 1;
    _lastCoalesceKey = coalesceKey;
    _lastCaptureTime = now;
  }

  PresentationSnapshot? undo() {
    if (!canUndo) return null;
    return PresentationSnapshot(
      json: _snapshots[--_cursor],
      isUndo: true,
    );
  }

  PresentationSnapshot? redo() {
    if (!canRedo) return null;
    return PresentationSnapshot(
      json: _snapshots[++_cursor],
      isUndo: false,
    );
  }

  void notifyExternalRestore() {
    _lastCoalesceKey = null;
  }
}

class PresentationSnapshot {
  final String json;
  final bool isUndo;

  const PresentationSnapshot({required this.json, required this.isUndo});

  Presentation parse() => Presentation.fromJson(
        jsonDecode(json) as Map<String, dynamic>,
      );
}
