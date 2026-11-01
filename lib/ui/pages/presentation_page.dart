import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/morph_engine.dart';
import 'package:slide/document/models/slide_timeline.dart';
import 'package:slide/ui/components/element_content_view.dart';
import 'package:window_manager/window_manager.dart';

/// Immersive full-screen player. Click, Space, Right or Down advance;
/// Shift+Space, Left or Up go back; Escape leaves and restores the window.
class PresentationPage extends StatefulWidget {
  final Presentation presentation;

  /// The design surface every slide is authored on (matches the editor
  /// canvas); presentation scales it uniformly to the window.
  static const double stageWidth = 1600;
  static const double stageHeight = 900;

  const PresentationPage({super.key, required this.presentation});

  @override
  State<PresentationPage> createState() => _PresentationPageState();
}

class _PresentationPageState extends State<PresentationPage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  int _index = 0;
  bool _chromeVisible = true;
  bool _finished = false;
  double _elapsedMs = 0;
  final List<_ClickRun> _clickRuns = [];
  SlideTimeline? _timeline;
  _MorphRun? _morphRun;

  Slide? get _currentSlide =>
      widget.presentation.slides.isEmpty ? null : widget.presentation.slides[_index];

  @override
  void initState() {
    super.initState();
    _enterFullScreen();
    _restartClock();
  }

  void _restartClock() {
    _elapsedMs = 0;
    _clickRuns.clear();
    // A morph left over from an interrupted transition must not outlive the
    // slide it belonged to; going back mid-morph would otherwise freeze the
    // old pair overlay on top of the new slide.
    _morphRun = null;
    final slide = _currentSlide;
    _timeline = slide == null
        ? null
        : SlideTimeline.build(slide.animations, includeOnClick: true);
    if (_ticker.isActive) _ticker.stop();
    // The ticker drives the morph clock too, so it must run even when the
    // incoming slide has no animations of its own — otherwise _elapsedMs
    // stays at zero and the transition freezes on its first frame.
    if ((_timeline?.totalMs ?? 0) > 0 || _morphRun != null) _ticker.start();
  }

  void _onTick(Duration elapsed) {
    setState(() => _elapsedMs = elapsed.inMicroseconds / 1000);
    final total = _timeline?.totalMs ?? 0;
    var busy = _elapsedMs < total;
    for (final r in _clickRuns) {
      if (_elapsedMs - r.startMs < r.anim.delayMs + r.anim.durationMs) busy = true;
    }
    if (_morphRun != null &&
        _elapsedMs - _morphRun!.startMs >= _morphRun!.spec.durationMs) {
      _morphRun = null;
    }
    if (_morphRun != null) busy = true;
    if (!busy && _ticker.isActive) _ticker.stop();
  }

  void _fireClickAnimsFor(String elementId) {
    final tl = _timeline;
    if (tl == null) return;
    for (final anim in tl.clickAnimationsFor(elementId)) {
      _clickRuns.add(_ClickRun(anim, _elapsedMs));
    }
    if (!_ticker.isActive) _ticker.start();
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
      final from = _currentSlide!;
      final to = widget.presentation.slides[_index + 1];
      // Either endpoint may opt in; the duration comes from whichever slide
      // actually declared the transition.
      final durationMs =
          from.morphTransition ? from.morphDurationMs : to.morphDurationMs;
      setState(() {
        _index += 1;
        // The clock reset clears any stale run first; the fresh morph run is
        // assigned AFTER it (assigning before would be wiped again) and the
        // ticker is then guaranteed to keep driving the transition even for
        // slides without their own animations.
        _restartClock();
        if (from.morphTransition || to.morphTransition) {
          final r = MorphEngine.pair(from, to);
          final hasContent = r.pairs.isNotEmpty ||
              r.onlyFrom.isNotEmpty ||
              r.onlyTo.isNotEmpty;
          if (hasContent) {
            _morphRun = _MorphRun(
              _PendingMorph(
                pairs: r.pairs,
                onlyFrom: r.onlyFrom,
                onlyTo: r.onlyTo,
                durationMs: durationMs,
              ),
              0,
            );
            if (!_ticker.isActive) _ticker.start();
          }
        }
      });
    } else {
      // Past the last slide: show the closing screen.
      setState(() => _finished = true);
    }
  }

  void _goPrevious() {
    if (_index > 0) {
      setState(() {
        _index -= 1;
        _restartClock();
      });
    }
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


  Map<String, ElementAnimState> _combinedStates(Slide slide) {
    final tl = _timeline;
    if (tl == null) return {};
    final extraScheduled = <ScheduledAnimation>[
      ...tl.scheduled.where((s) => s.animation.trigger != AnimationTrigger.onClick),
      for (final run in _clickRuns)
        ScheduledAnimation(run.anim, run.startMs.toInt()),
    ];
    var total = tl.totalMs;
    for (final r in _clickRuns) {
      final end = (r.startMs + r.anim.delayMs + r.anim.durationMs).toInt();
      total = total > end ? total : end;
    }
    final combined = SlideTimeline(extraScheduled, total.toInt());
    return combined.statesAt(_elapsedMs);
  }

  Widget _animatedPositioned(
      dynamic element, ElementAnimState? st, VoidCallback onTap) {
    final b = element.boundingBox as List<double>;
    Widget content = ElementContentView(element: element);
    if (st != null) {
      if (st.rotation != null) {
        // Track values are degrees, matching element.rotation.
        content = Transform.rotate(
            angle: st.rotation! * math.pi / 180, child: content);
      }
      if (st.opacity != null) {
        content = Opacity(opacity: st.opacity!.clamp(0.0, 1.0), child: content);
      }
      if (_hasClickAnim(element.id as String)) {
        content = GestureDetector(onTap: onTap, child: MouseRegion(cursor: SystemMouseCursors.click, child: content));
      }
      return Positioned(
        left: st.x ?? b[0],
        top: st.y ?? b[1],
        width: st.width ?? b[2],
        height: st.height ?? b[3],
        child: content,
      );
    }
    if (_hasClickAnim(element.id as String)) {
      content = GestureDetector(onTap: onTap, child: MouseRegion(cursor: SystemMouseCursors.click, child: content));
    }
    return Positioned(left: b[0], top: b[1], width: b[2], height: b[3], child: content);
  }

  bool _hasClickAnim(String elementId) =>
      _timeline?.clickAnimationsFor(elementId).isNotEmpty ?? false;


  List<Widget> _morphChildren(_MorphRun run) {
    final raw =
        ((_elapsedMs - run.startMs) / run.spec.durationMs).clamp(0.0, 1.0);
    final t = Curves.easeInOut.transform(raw);
    final kids = <Widget>[];
    for (final pair in run.spec.pairs) {
      final box = MorphEngine.lerpBox(
          pair.from.boundingBox, pair.to.boundingBox, t);
      Widget content = ElementContentView(element: pair.to);
      final rotation =
          MorphEngine.lerpRotation(pair.from.rotation, pair.to.rotation, t);
      if (rotation != 0) {
        // Track values are degrees, matching element.rotation.
        content = Transform.rotate(angle: rotation * math.pi / 180, child: content);
      }
      kids.add(Positioned(
        left: box[0],
        top: box[1],
        width: box[2],
        height: box[3],
        child: Opacity(
          opacity: lerpDouble(pair.from.opacity, pair.to.opacity, t)!
              .clamp(0.0, 1.0),
          child: content,
        ),
      ));
    }
    for (final e in run.spec.onlyFrom) {
      kids.add(Positioned(
        left: e.boundingBox[0],
        top: e.boundingBox[1],
        width: e.boundingBox[2],
        height: e.boundingBox[3],
        child: Opacity(
          opacity: ((1 - t) * e.opacity).clamp(0.0, 1.0),
          child: ElementContentView(element: e),
        ),
      ));
    }
    for (final e in run.spec.onlyTo) {
      kids.add(Positioned(
        left: e.boundingBox[0],
        top: e.boundingBox[1],
        width: e.boundingBox[2],
        height: e.boundingBox[3],
        child: Opacity(
          opacity: (t * e.opacity).clamp(0.0, 1.0),
          child: ElementContentView(element: e),
        ),
      ));
    }
    return kids;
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
                        // The slide is designed on a fixed stage; the
                        // presentation scales that whole stage to fit the
                        // window so layouts match build mode pixel-for-pixel
                        // (uniformly, never stretched).
                        child: ClipRect(
                          child: FittedBox(
                            fit: BoxFit.contain,
                            alignment: Alignment.center,
                            child: SizedBox(
                              width: PresentationPage.stageWidth,
                              height: PresentationPage.stageHeight,
                              child: Stack(
                                children: _morphRun == null
                                    ? [
                                        for (final element in slide.elements)
                                          _animatedPositioned(
                                            element,
                                            _combinedStates(slide)[element.id],
                                            () => _fireClickAnimsFor(
                                                element.id),
                                          ),
                                      ]
                                    : _morphChildren(_morphRun!),
                              ),
                            ),
                          ),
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


class _ClickRun {
  final ElementAnimation anim;
  final double startMs;
  const _ClickRun(this.anim, this.startMs);
}


class _PendingMorph {
  final List<MorphPair> pairs;
  final List<dynamic> onlyFrom;
  final List<dynamic> onlyTo;
  final int durationMs;

  const _PendingMorph({
    required this.pairs,
    required this.onlyFrom,
    required this.onlyTo,
    required this.durationMs,
  });
}

class _MorphRun {
  final _PendingMorph spec;
  final double startMs;
  const _MorphRun(this.spec, this.startMs);
}
