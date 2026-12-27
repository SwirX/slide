import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SingleActivator;

/// Central registry of editor keyboard shortcuts. Every binding, every
/// tooltip and the cheat-sheet overlay read from here, so rebinding only
/// touches this file.
class AppShortcuts {
  AppShortcuts._();

  /// Primary keys per action. Control is paired with meta automatically so
  /// the same action works on Windows/Linux and macOS layouts.
  static final Map<String, LogicalKeyboardKey> _primaryKeys = {
    // Document.
    'save': LogicalKeyboardKey.keyS,
    'undo': LogicalKeyboardKey.keyZ,
    'redo': LogicalKeyboardKey.keyY,
    'present': LogicalKeyboardKey.f5,

    // Clipboard / structure.
    'copy': LogicalKeyboardKey.keyC,
    'paste': LogicalKeyboardKey.keyV,
    'duplicate': LogicalKeyboardKey.keyD,
    'group': LogicalKeyboardKey.keyG,
    'ungroup': LogicalKeyboardKey.keyG,
    'selectAll': LogicalKeyboardKey.keyA,
    'rename': LogicalKeyboardKey.f2,
    'delete': LogicalKeyboardKey.delete,

    // Slides.
    'newSlide': LogicalKeyboardKey.keyM,
    'duplicateSlide': LogicalKeyboardKey.keyJ,
    'nextSlide': LogicalKeyboardKey.pageDown,
    'previousSlide': LogicalKeyboardKey.pageUp,

    // Tools (bare keys switch instantly).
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
    'chartTool': LogicalKeyboardKey.keyC,
    'tableTool': LogicalKeyboardKey.keyB,

    // View.
    'zoomIn': LogicalKeyboardKey.equal,
    'zoomOut': LogicalKeyboardKey.minus,
    'zoom100': LogicalKeyboardKey.digit0,
    'zoomFit': LogicalKeyboardKey.digit1,

    // Timeline.
    'playPause': LogicalKeyboardKey.space,
    'frameBack': LogicalKeyboardKey.comma,
    'frameForward': LogicalKeyboardKey.period,
    'timelineToggle': LogicalKeyboardKey.backslash,

    // Help.
    'shortcutSheet': LogicalKeyboardKey.slash,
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

  /// Tool name to registry action. Single letters switch tools instantly;
  /// repeating the shape-family key cycles its variants.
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
    'chart': 'chartTool',
    'table': 'tableTool',
  };

  /// Draw-shape cycle order for repeated presses of any shape key.
  static const List<String> shapeCycle = [
    'rectangle',
    'circle',
    'triangle',
    'star',
    'line',
    'arrow',
  ];

  /// Human readable hint like "(Ctrl+S) Save document". Function keys are
  /// shown bare since they need no modifier.
  static String hint(String action, String label) {
    final k = _primaryKeys[action];
    if (k == null) return label;
    final label2 = k.keyLabel.length == 1
        ? k.keyLabel.toUpperCase()
        : k.keyLabel;
    if (k.keyLabel.startsWith('F')) return '(F${_fnNumber(k)}) $label';
    return '(Ctrl+$label2) $label';
  }

  static String _fnNumber(LogicalKeyboardKey k) =>
      k.keyLabel.startsWith('F') ? k.keyLabel.substring(1) : k.keyLabel;

  /// The printable cheat sheet, grouped. Rendered by the in-editor overlay
  /// (press ?) and reusable by the settings page.
  static const List<(String, String, String)> cheatSheet = [
    // (group, action, keys)
    ('File', 'Save', 'Ctrl+S'),
    ('File', 'New slide', 'Ctrl+M'),
    ('File', 'Duplicate slide', 'Ctrl+J'),
    ('File', 'Present', 'F5'),
    ('Edit', 'Undo / Redo', 'Ctrl+Z / Ctrl+Y'),
    ('Edit', 'Copy / Paste', 'Ctrl+C / Ctrl+V'),
    ('Edit', 'Duplicate element', 'Ctrl+D'),
    ('Edit', 'Select all', 'Ctrl+A'),
    ('Edit', 'Rename layer', 'F2'),
    ('Edit', 'Delete element', 'Del'),
    ('Edit', 'Group / Ungroup', 'Ctrl+G / Ctrl+Shift+G'),
    ('Edit', 'Nudge 1px / 10px', 'Arrows / Shift+Arrows'),
    ('Tools', 'Select · Text · Pen · Image', 'V · T · P · I'),
    ('Tools', 'Shapes (repeat key to cycle)', 'R O Y W L A'),
    ('Tools', 'Finish drawing returns to Select', 'release mouse'),
    ('View', 'Zoom in / out', 'Ctrl+= / Ctrl+-'),
    ('View', 'Zoom 100% / Fit window', 'Ctrl+0 / Ctrl+1'),
    ('View', 'Pan canvas', 'Middle-mouse drag'),
    ('View', 'Toggle keyframe bar', 'Ctrl+\\'),
    ('Timeline', 'Play / pause under playhead', 'Space'),
    ('Timeline', 'Step one frame (~33ms)', ', / .'),
    ('Timeline', 'Jump to start / end', 'Home / End'),
    ('Timeline', 'Multi-select frames', 'Shift-click · lane marquee'),
    ('Timeline', 'Copy / paste frames', 'Ctrl+C / Ctrl+V'),
    ('Canvas', 'Keep aspect while resizing', 'Shift+drag handle'),
    ('Canvas', 'Resize from center', 'Alt+drag handle'),
    ('Presenting', 'Next / previous', 'Click · Right · PgDn / Left · PgUp'),
    ('Presenting', 'Laser pointer', 'hold L or click with L toggled'),
    ('Presenting', 'Black screen', 'B'),
    ('Presenting', 'Presenter view', 'P'),
    ('Presenting', 'Exit', 'Esc'),
    ('Help', 'This cheat sheet', '?'),
  ];
}
