import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:window_manager/window_manager.dart';

/// In-app replacement for the native OS title bar (the window is created
/// with TitleBarStyle.hidden in main). Drag anywhere to move the window;
/// Windows/Linux draw their own minimize/maximize/close controls, while
/// macOS keeps the native traffic lights and just reserves space for them.
class AppTitleBar extends StatefulWidget {
  final String title;

  /// Optional trailing widgets rendered before the window controls.
  final List<Widget> trailing;

  const AppTitleBar({super.key, required this.title, this.trailing = const []});

  @override
  State<AppTitleBar> createState() => _AppTitleBarState();
}

class _AppTitleBarState extends State<AppTitleBar> with WindowListener {
  static final bool _isMac = Platform.isMacOS;
  static final bool _drawControls =
      Platform.isWindows || Platform.isLinux;

  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _refreshMaximized();
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  Future<void> _refreshMaximized() async {
    try {
      final value = await windowManager.isMaximized();
      if (mounted && value != _maximized) setState(() => _maximized = value);
    } catch (_) {}
  }

  @override
  void onWindowMaximize() => setState(() => _maximized = true);

  @override
  void onWindowUnmaximize() => setState(() => _maximized = false);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      decoration: const BoxDecoration(
        color: Ds.panel,
        border: Border(bottom: BorderSide(color: Ds.hairline)),
      ),
      child: Row(
        children: [
          // macOS traffic lights float over the content area.
          if (_isMac) const SizedBox(width: 78),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: Ds.accent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  widget.title,
                  style: TextStyle(
                    fontFamily: Ds.family,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Ds.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            // The whole strip drags the window; interactive children opt out.
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) => windowManager.startDragging(),
              onDoubleTap: () => _toggleMaximize(),
              child: const SizedBox.expand(),
            ),
          ),
          ...widget.trailing,
          if (_drawControls) ...[
            const SizedBox(width: 6),
            _WindowButton(
              icon: Icons.horizontal_rule_rounded,
              tooltip: 'Minimize',
              onTap: () => windowManager.minimize(),
            ),
            _WindowButton(
              icon: _maximized
                  ? Icons.filter_center_focus_outlined
                  : Icons.crop_square_rounded,
              iconSize: _maximized ? 13 : 12,
              tooltip: _maximized ? 'Restore' : 'Maximize',
              onTap: _toggleMaximize,
            ),
            _WindowButton(
              icon: Icons.close_rounded,
              tooltip: 'Close',
              danger: true,
              onTap: () => windowManager.close(),
            ),
            const SizedBox(width: 4),
          ],
        ],
      ),
    );
  }

  Future<void> _toggleMaximize() async {
    try {
      if (await windowManager.isMaximized()) {
        await windowManager.unmaximize();
      } else {
        await windowManager.maximize();
      }
    } catch (_) {}
  }
}

/// Square flat window control with hover states; close tints red like every
/// native chrome does.
class _WindowButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool danger;
  final double iconSize;

  const _WindowButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.danger = false,
    this.iconSize = 14,
  });

  @override
  State<_WindowButton> createState() => _WindowButtonState();
}

class _WindowButtonState extends State<_WindowButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.danger
        ? (_hover ? Ds.danger : Colors.transparent)
        : _hover
            ? Ds.hover
            : Colors.transparent;
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 450),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            width: 34,
            height: 28,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(Ds.rSm),
            ),
            child: Icon(
              widget.icon,
              size: widget.iconSize,
              color: widget.danger && _hover ? Colors.white : Ds.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
