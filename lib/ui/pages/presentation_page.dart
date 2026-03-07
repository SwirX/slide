import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/ui/components/element_content_view.dart';
import 'package:window_manager/window_manager.dart';

/// Immersive full-screen player. Click, Space, Right or Down advance;
/// Shift+Space, Left or Up go back; Escape leaves and restores the window.
class PresentationPage extends StatefulWidget {
  final Presentation presentation;

  const PresentationPage({super.key, required this.presentation});

  @override
  State<PresentationPage> createState() => _PresentationPageState();
}

class _PresentationPageState extends State<PresentationPage> {
  int _index = 0;
  bool _chromeVisible = true;
  bool _finished = false;

  Slide? get _currentSlide =>
      widget.presentation.slides.isEmpty ? null : widget.presentation.slides[_index];

  @override
  void initState() {
    super.initState();
    _enterFullScreen();
  }

  Future<void> _enterFullScreen() async {
    try {
      await windowManager.ensureInitialized();
      await windowManager.setFullScreen(true);
    } catch (_) {
      // Window control is best-effort; playback works windowed too.
    }
  }

  Future<void> _leaveFullScreen() async {
    try {
      await windowManager.setFullScreen(false);
    } catch (_) {}
  }

  void _exitPresentation() {
    _leaveFullScreen().whenComplete(() {
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    });
  }

  void _goNext() {
    if (_finished) {
      // The closing screen itself advances to exit.
      _exitPresentation();
      return;
    }
    if (_index < widget.presentation.slides.length - 1) {
      setState(() => _index += 1);
    } else {
      // Past the last slide: show the closing screen.
      setState(() => _finished = true);
    }
  }

  void _goPrevious() {
    if (_index > 0) setState(() => _index -= 1);
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      _exitPresentation();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.space) {
      if (HardwareKeyboard.instance.isShiftPressed) {
        _goPrevious();
      } else {
        _goNext();
      }
      return KeyEventResult.handled;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowRight:
      case LogicalKeyboardKey.arrowDown:
      case LogicalKeyboardKey.pageDown:
        _goNext();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowLeft:
      case LogicalKeyboardKey.arrowUp:
      case LogicalKeyboardKey.pageUp:
        _goPrevious();
        return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final slide = _currentSlide;
    return Focus(
      autofocus: true,
      onKeyEvent: _handleKey,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _goNext,
          child: MouseRegion(
            onHover: (_) {
              if (!_chromeVisible) setState(() => _chromeVisible = true);
            },
            child: Stack(
              children: [
                if (_finished)
                  const Positioned.fill(child: _EndCard())
                else if (slide != null)
                  Center(
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Container(
                        color: parseHexColor(slide.backgroundColorHex),
                        child: Stack(
                          children: [
                            for (final element in slide.elements)
                              Positioned(
                                left: element.boundingBox[0],
                                top: element.boundingBox[1],
                                width: element.boundingBox[2],
                                height: element.boundingBox[3],
                                child: ElementContentView(element: element),
                              ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  const Center(child: Text('Empty deck')),
                if (!_finished)
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 250),
                    opacity: _chromeVisible ? 1.0 : 0.0,
                    child: IgnorePointer(
                      ignoring: !_chromeVisible,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: _SlideCounterChip(
                            current: _index + 1,
                            total: widget.presentation.slides.length,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Black closing screen shown after the final slide.
class _EndCard extends StatelessWidget {
  const _EndCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle_outline,
              size: 56, color: Colors.white24),
          const SizedBox(height: 22),
          const Text('End of presentation',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: Colors.white)),
          const SizedBox(height: 10),
          Text('Press space or click to close',
              style: TextStyle(
                  fontSize: 13, color: Colors.white.withValues(alpha: 0.5))),
        ],
      ),
    );
  }
}

class _SlideCounterChip extends StatelessWidget {
  final int current;
  final int total;

  const _SlideCounterChip({required this.current, required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$current / $total',
        style: const TextStyle(color: Colors.white70, fontSize: 12),
      ),
    );
  }
}
