import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SingleActivator;

/// Central registry of editor keyboard shortcuts. Every binding and every
/// tooltip label reads from here, so rebinding for a future settings page
/// only touches this file.
class AppShortcuts {
  AppShortcuts._();

  /// Primary keys per action. Control is paired with meta automatically so
  /// the same action works on Windows/Linux and macOS layouts.
  static final Map<String, LogicalKeyboardKey> _primaryKeys = {
    'save': LogicalKeyboardKey.keyS,
    'undo': LogicalKeyboardKey.keyZ,
    'redo': LogicalKeyboardKey.keyY,
    'duplicate': LogicalKeyboardKey.keyD,
    'copy': LogicalKeyboardKey.keyC,
    'paste': LogicalKeyboardKey.keyV,
    'group': LogicalKeyboardKey.keyG,
    'ungroup': LogicalKeyboardKey.keyG,
    'present': LogicalKeyboardKey.f5,
    'selectTool': LogicalKeyboardKey.keyV,
    'textTool': LogicalKeyboardKey.keyT,
    'penTool': LogicalKeyboardKey.keyP,
    'imageTool': LogicalKeyboardKey.keyI,
    'shapeTool': LogicalKeyboardKey.keyR,
    'circleTool': LogicalKeyboardKey.keyO,
    'triangleTool': LogicalKeyboardKey.keyY,
    'starTool': LogicalKeyboardKey.keyW,
    'lineTool': LogicalKeyboardKey.keyL,
    'arrowTool': LogicalKeyboardKey.keyA,
  };

  static LogicalKeyboardKey key(String action) =>
      _primaryKeys[action] ?? LogicalKeyboardKey.f1;

  /// All activators for an action: control variant plus meta variant.
  /// Modifier actions never fire on the bare letter; tools use [plain].
  static List<SingleActivator> activators(String action, {bool shift = false}) {
    final k = key(action);
    return [
      SingleActivator(k, control: true, shift: shift),
      SingleActivator(k, meta: true, shift: shift),
    ];
  }

  /// Plain-key activator (no modifiers), e.g. bare tool toggles.
  static SingleActivator plain(String action) => SingleActivator(key(action));

  /// Tool name to registry action. Single letters switch tools instantly.
  static const Map<String, String> toolActions = {
    'select': 'selectTool',
    'text': 'textTool',
    'pen': 'penTool',
    'image': 'imageTool',
    'rectangle': 'shapeTool',
    'circle': 'circleTool',
    'triangle': 'triangleTool',
    'star': 'starTool',
    'line': 'lineTool',
    'arrow': 'arrowTool',
  };

  static String _keyLabel(LogicalKeyboardKey k) {
    final name = k.keyLabel;
    return name.length == 1 ? name.toUpperCase() : name;
  }

  /// Human readable hint like "(Ctrl+S) Save document". Function keys are
  /// shown bare since they need no modifier.
  static String hint(String action, String label) {
    final k = _primaryKeys[action];
    if (k == null) return label;
    if (k.keyLabel.startsWith('F')) return '(${_keyLabel(k)}) $label';
    return '(Ctrl+${_keyLabel(k)}) $label';
  }
}
