import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/element_copy.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/morph_engine.dart';
import 'package:slide/document/models/slide_timeline.dart';
import 'package:slide/ui/components/element_content_view.dart';
import 'package:slide/ui/theme/design.dart';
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

  // Presenting tools.
  final DateTime _startedAt = DateTime.now();
  bool _laserOn = false;
  bool _blackScreen = false;
  bool _presenterHud = false;
  final List<({Offset pos, DateTime at})> _laserTrail = [];

  Slide? get _currentSlide =>
      widget.presentation.slides.isEmpty ? null : widget.presentation.slides[_index];

  Slide? get _nextSlide =>
      (_index + 1 < widget.presentation.slides.length)
          ? widget.presentation.slides[_index + 1]
          : null;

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
    // The laser trail fades on the same clock.
    if (_laserOn && _laserTrail.isNotEmpty) {
      final cutoff = DateTime.now().subtract(const Duration(milliseconds: 700));
      _laserTrail.removeWhere((p) => p.at.isBefore(cutoff));
      busy = true;
    }
    if (!busy && _ticker.isActive) _ticker.stop();
  }

  void _toggleLaser() {
    setState(() {
      _laserOn = !_laserOn;
      if (!_laserOn) {
        _laserTrail.clear();
      }
    });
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
      // Tools unwind before the presentation itself closes.
      if (_laserOn) {
        _toggleLaser();
        return KeyEventResult.handled;
      }
      if (_blackScreen) {
        setState(() => _blackScreen = false);
        return KeyEventResult.handled;
      }
      if (_presenterHud) {
        setState(() => _presenterHud = false);
        return KeyEventResult.handled;
      }
      _exitPresentation();
      return KeyEventResult.handled;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.keyL:
        _toggleLaser();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyB:
        setState(() => _blackScreen = !_blackScreen);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyP:
        setState(() => _presenterHud = !_presenterHud);
        return KeyEventResult.handled;
    }
    if (_blackScreen) {
      // Any advance key wakes the stage first.
      setState(() => _blackScreen = false);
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
    // Deck curves must reach the evaluator here too, or a presentation plays a
    // custom-eased keyframe as linear.
    return combined.statesAt(
      _elapsedMs,
      extraCurves: widget.presentation.customCurves,
    );
  }

  /// Renders one element at its animated pose.
  ///
  /// The pose is folded into an element copy rather than layered on with wrapper
  /// widgets. Wrappers could only express position, rotation and opacity, so an
  /// animated fill colour or corner radius was computed and then discarded.
  Widget _animatedPositioned(
      Element element, ElementAnimState? st, VoidCallback onTap) {
    final posed = st == null ? element : _poseElement(element, st);
    final box = posed.boundingBox;

    Widget content = ElementContentView(element: posed, interactiveMedia: true);

    if (posed.rotation != 0) {
      // Track values are degrees, matching element.rotation.
      content = Transform.rotate(
        angle: posed.rotation * math.pi / 180,
        child: content,
      );
    }

    if (_hasClickAnim(element.id)) {
      content = GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: content,
        ),
      );
    }

    return Positioned(
      left: box[0],
      top: box[1],
      width: box[2],
      height: box[3],
      child: content,
    );
  }

  /// Folds an animated state into a copy of [element].
  ///
  /// Opacity stays on the element rather than in an [Opacity] wrapper because
  /// [ElementContentView] already applies `element.opacity`; wrapping as well
  /// multiplied it twice.
  Element _poseElement(Element element, ElementAnimState st) {
    final box = element.boundingBox;
    return element.copyWithFields(
      boundingBox: st.affectsGeometry
          ? [
              st.x ?? box[0],
              st.y ?? box[1],
              st.width ?? box[2],
              st.height ?? box[3],
            ]
          : null,
      rotation: st.rotation,
      opacity: st.opacity,
      cornerRadius: st.cornerRadius,
      fillColorHex: st.fillColorHex,
    );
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
      Widget content = ElementContentView(element: pair.to, interactiveMedia: true);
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
          onTap: _laserOn
              ? null // Laser mode owns clicks; the stage never advances.
              : _goNext,
          onPanUpdate: _laserOn
              ? (d) {
                  _laserTrail.add((pos: d.globalPosition, at: DateTime.now()));
                  if (!_ticker.isActive) _ticker.start();
                }
              : null,
          child: MouseRegion(
            cursor: _laserOn
                ? SystemMouseCursors.none
                : MouseCursor.defer,
            onHover: (d) {
              if (_laserOn && !_ticker.isActive) _ticker.start();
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
                // Laser trail: red dots fading over ~700ms, painted above
                // the stage.
                if (_laserOn)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _LaserPainter(trail: _laserTrail),
                      ),
                    ),
                  ),
                // Presenter HUD: notes, next slide and the clock — visible
                // only on this screen, never recorded or exported.
                if (_presenterHud && !_finished && !_blackScreen)
                  Positioned(
                    left: 24,
                    top: 24,
                    width: 340,
                    child: _PresenterHud(
                      current: _index + 1,
                      total: widget.presentation.slides.length,
                      elapsed: DateTime.now().difference(_startedAt),
                      notes: slide?.notes ?? '',
                      nextTitle: _nextSlide?.title,
                      nextElements: _nextSlide?.elements ?? const [],
                    ),
                  ),
                if (_blackScreen && !_finished)
                  const Positioned.fill(
                    child: ColoredBox(color: Colors.black),
                  ),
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

/// Fading red laser trail.
class _LaserPainter extends CustomPainter {
  final List<({Offset pos, DateTime at})> trail;

  _LaserPainter({required this.trail});

  @override
  void paint(Canvas canvas, Size size) {
    final now = DateTime.now();
    for (final p in trail) {
      final age = now.difference(p.at).inMilliseconds / 700;
      if (age >= 1) continue;
      final alpha = (1 - age);
      canvas.drawCircle(
        p.pos,
        6,
        Paint()
          ..color = const Color(0xFFFF3B30).withValues(alpha: 0.85 * alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(
        p.pos,
        2.5,
        Paint()..color = Colors.white.withValues(alpha: 0.9 * alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LaserPainter old) => true;
}

/// On-screen presenter aid: elapsed clock, position, speaker notes and a
/// peek at the next slide. Press P to toggle; it never appears on exports.
class _PresenterHud extends StatelessWidget {
  final int current;
  final int total;
  final Duration elapsed;
  final String notes;
  final String? nextTitle;
  final List<dynamic> nextElements;

  const _PresenterHud({
    required this.current,
    required this.total,
    required this.elapsed,
    required this.notes,
    this.nextTitle,
    required this.nextElements,
  });

  String get _clock {
    final m = elapsed.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = elapsed.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '${elapsed.inHours > 0 ? '${elapsed.inHours}:' : ''}$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(_clock,
                  style: TextStyle(
                      fontFamily: Ds.family,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: Colors.white)),
              const Spacer(),
              Text('$current / $total',
                  style: TextStyle(fontFamily: Ds.family, fontSize: 13,
                      color: Colors.white70)),
            ],
          ),
          const SizedBox(height: 10),
          if (notes.trim().isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 180),
              child: SingleChildScrollView(
                child: Text(notes,
                    style: TextStyle(
                        fontFamily: Ds.family,
                        fontSize: 13.5,
                        height: 1.45,
                        color: Colors.white)),
              ),
            )
          else
            Text('No notes for this slide — add them in Slide tab.',
                style: TextStyle(fontFamily: Ds.family, fontSize: 12,
                    fontStyle: FontStyle.italic, color: Colors.white38)),
          const SizedBox(height: 12),
          if (nextTitle != null || nextElements.isNotEmpty) ...[
            Text('NEXT',
                style: TextStyle(
                    fontFamily: Ds.family,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                    color: Colors.white38)),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Container(
                width: 220,
                height: 124,
                color: Colors.white10,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: PresentationPage.stageWidth,
                    height: PresentationPage.stageHeight,
                    child: Stack(
                      children: [
                        for (final e in nextElements)
                          Positioned(
                            left: e.boundingBox[0],
                            top: e.boundingBox[1],
                            width: e.boundingBox[2],
                            height: e.boundingBox[3],
                            child: ElementContentView(element: e),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text('L laser · B black · P hide · Esc exits tools',
              style: TextStyle(fontFamily: Ds.family, fontSize: 10,
                  color: Colors.white38)),
        ],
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
