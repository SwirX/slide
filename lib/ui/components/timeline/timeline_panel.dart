import 'dart:math' as math;

import 'package:flutter/material.dart' hide Element;

import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/document/models/keyframe.dart';
import 'package:slide/ui/components/color_field.dart';
import 'package:slide/ui/controllers/timeline_controller.dart';
import 'package:slide/ui/theme/design.dart';

/// Bottom keyframe bar: transport controls, a time ruler, clip bars with
/// draggable keyframe diamonds, and a mini inspector for the selected frame.
class TimelinePanel extends StatefulWidget {
  final TimelineController controller;
  final String Function(String elementId) labelFor;
  final List<CurveDef> customCurves;

  /// The element currently selected on the canvas, if exactly one is picked.
  /// Elements without a clip get an "Add clip" action so keyframing can
  /// start without applying a preset first.
  final String? canvasSelectedElementId;
  final ValueChanged<String>? onSelectElement;
  final VoidCallback? onClose;

  const TimelinePanel({
    super.key,
    required this.controller,
    required this.labelFor,
    this.customCurves = const [],
    this.canvasSelectedElementId,
    this.onSelectElement,
    this.onClose,
  });

  @override
  State<TimelinePanel> createState() => _TimelinePanelState();
}

class _TimelinePanelState extends State<TimelinePanel> {
  static const double kPad = 14;
  static const double kLabelsWidth = 168;
  static const double kRulerHeight = 26;

  late final ScrollController _hScroll = ScrollController();
  final Set<String> _collapsedClips = {};

  TimelineController get c => widget.controller;

  @override
  void dispose() {
    _hScroll.dispose();
    super.dispose();
  }

  double get contentWidth => c.totalMs * c.pxPerMs + kPad * 2 + 240;

  double get lanesHeight {
    var h = 8.0;
    for (final r in c.rows()) {
      h += 30;
      if (!_collapsedClips.contains(r.anim.id)) {
        h += r.anim.tracks.length * 22.0 + 4;
      }
    }
    return math.max(h, 60);
  }

  int _rulerStep() {
    for (final s in const [50, 100, 200, 400, 1000, 2000]) {
      if (s * c.pxPerMs >= 56) return s;
    }
    return 4000;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        return Container(
          height: 238,
          decoration: const BoxDecoration(
            color: Ds.panel,
            border: Border(top: BorderSide(color: Ds.hairline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _transport(),
              const Hairline(),
              Expanded(child: _body()),
              if (_hasSelection()) ...[
                const Hairline(),
                _keyframeInspector(),
              ],
            ],
          ),
        );
      },
    );
  }

  bool _hasSelection() =>
      c.selectedAnimId != null &&
      c.selectedProperty != null &&
      c.selectedKfIndex != null;

  /// Whether the canvas-selected element already owns a motion clip.
  bool get _selectionHasClip {
    final id = widget.canvasSelectedElementId;
    if (id == null) return false;
    return c.rows().any((r) => r.anim.targetElementId == id);
  }

  // ------------------------------------------------------------ transport

  Widget _transport() {
    final posSec = (c.playheadMs / 1000).toStringAsFixed(2);
    final totSec = (c.totalMs / 1000).toStringAsFixed(2);
    return SizedBox(
      height: 38,
      child: Row(
        children: [
          const SizedBox(width: 8),
          GhostIconButton(
            icon: Icons.keyboard_double_arrow_down_rounded,
            tooltip: 'Hide timeline',
            size: 26,
            iconSize: 15,
            onTap: widget.onClose ?? c.toggleVisible,
          ),
          const SizedBox(width: 4),
          const Hairline(vertical: true),
          const SizedBox(width: 6),
          GhostIconButton(
            icon: Icons.skip_previous_rounded,
            tooltip: 'Back to start',
            size: 26,
            iconSize: 16,
            onTap: () => c.seek(0),
          ),
          GhostIconButton(
            icon: c.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            tooltip: c.playing ? 'Pause' : 'Play',
            size: 26,
            iconSize: 17,
            active: true,
            onTap: c.togglePlay,
          ),
          const SizedBox(width: 6),
          Text(
            '${posSec}s / ${totSec}s',
            style: TextStyle(
              fontFamily: Ds.family,
              fontSize: 11.5,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: Ds.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
          GhostIconButton(
            icon: Icons.motion_photos_on_outlined,
            tooltip: c.autoKeyEnabled
                ? 'Auto-key on — editing an object under the playhead '
                    'writes keyframes'
                : 'Auto-key off — edits never write keyframes',
            size: 26,
            iconSize: 15,
            active: c.autoKeyEnabled,
            onTap: () => setState(() => c.toggleAutoKey()),
          ),
          const Spacer(),
          if (widget.canvasSelectedElementId != null && !_selectionHasClip)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: FlatActionButton(
                label: 'Add clip',
                icon: Icons.movie_filter_outlined,
                expanded: false,
                onTap: () =>
                    c.addClipFor(widget.canvasSelectedElementId!),
              ),
            ),
          if (c.selectedAnimId != null)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: FlatActionButton(
                label: 'Key all',
                icon: Icons.key_outlined,
                expanded: false,
                onTap: () => c.keyAllProperties(c.selectedAnimId!),
              ),
            ),
          if (c.selectedAnimId != null)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: FlatActionButton(
                label: 'Capture pose',
                icon: Icons.photo_camera_outlined,
                expanded: false,
                onTap: () => c.capturePose(c.selectedAnimId!),
              ),
            ),
          SizedBox(
            width: 90,
            child: MiniSlider(
              value: c.pxPerMs,
              min: 0.04,
              max: 1.6,
              onChanged: c.setZoom,
            ),
          ),
          const SizedBox(width: 4),
          GhostIconButton(
            icon: Icons.add_rounded,
            tooltip: 'Zoom in',
            size: 24,
            iconSize: 14,
            onTap: () => c.setZoom(c.pxPerMs * 1.35),
          ),
          GhostIconButton(
            icon: Icons.remove_rounded,
            tooltip: 'Zoom out',
            size: 24,
            iconSize: 14,
            onTap: () => c.setZoom(c.pxPerMs / 1.35),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- body

  Widget _body() {
    final rows = c.rows();
    if (rows.isEmpty) return _emptyState();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ------------------------------------------------------ label rail
        SizedBox(
          width: kLabelsWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: kRulerHeight,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: Text('CLIPS', style: Ds.tiny.copyWith(fontSize: 9)),
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final row in rows) ..._labelBlock(row),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const Hairline(vertical: true),

        // ------------------------------------------------------- time area
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Ruler: same horizontal controller so it stays glued to the
              // lanes below, but never user-scrolls itself.
              SizedBox(
                height: kRulerHeight,
                child: SingleChildScrollView(
                  controller: _hScroll,
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanStart: (d) {
                      c.beginScrub();
                      c.seek(_msAt(d.localPosition.dx));
                    },
                    onPanUpdate: (d) => c.seek(_msAt(d.localPosition.dx)),
                    onPanEnd: (_) => c.endScrub(),
                    onTapDown: (d) => c.seek(_msAt(d.localPosition.dx)),
                    child: CustomPaint(
                      size: Size(contentWidth, kRulerHeight),
                      painter: _RulerPainter(
                        pad: kPad,
                        pxPerMs: c.pxPerMs,
                        playheadX: xForMs(c.playheadMs),
                        totalMs: c.totalMs.toDouble(),
                        step: _rulerStep().toDouble(),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    controller: _hScroll,
                    child: SizedBox(
                      width: contentWidth,
                      height: lanesHeight + kRulerHeight,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _GridPainter(
                                pad: kPad,
                                pxPerMs: c.pxPerMs,
                                playheadX: xForMs(c.playheadMs),
                                step: _rulerStep().toDouble(),
                              ),
                            ),
                          ),
                          ..._laneWidgets(rows),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  double xForMs(double ms) => kPad + ms * c.pxPerMs;

  double _msAt(double localX) =>
      ((localX - kPad) / c.pxPerMs).clamp(0, c.totalMs.toDouble());

  Widget _emptyState() {
    final canCreate =
        widget.canvasSelectedElementId != null && !_selectionHasClip;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'No clips yet — pick an effect in Animate, or start a blank one.',
            style: Ds.tiny.copyWith(color: Ds.textTertiary),
          ),
          if (canCreate) ...[
            const SizedBox(height: 10),
            FlatActionButton(
              label:
                  'Add motion clip for ${widget.labelFor(widget.canvasSelectedElementId!)}',
              icon: Icons.movie_filter_outlined,
              expanded: false,
              onTap: () => c.addClipFor(widget.canvasSelectedElementId!),
            ),
          ],
        ],
      ),
    );
  }

  // --------------------------------------------------------------- labels

  List<Widget> _labelBlock(ClipRow row) {
    final anim = row.anim;
    final collapsed = _collapsedClips.contains(anim.id);
    return [
      SizedBox(
        height: 30,
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: InkWellLike(
                onTap: () => setState(() {
                  collapsed
                      ? _collapsedClips.remove(anim.id)
                      : _collapsedClips.add(anim.id);
                }),
                child: Row(
                  children: [
                    AnimatedRotation(
                      turns: collapsed ? 0 : 0.25,
                      duration: const Duration(milliseconds: 120),
                      child: const Icon(Icons.expand_more_rounded,
                          size: 12, color: Ds.textTertiary),
                    ),
                    const SizedBox(width: 4),
                    ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxWidth: kLabelsWidth - 62),
                      child: Text(
                        widget.labelFor(anim.targetElementId),
                        overflow: TextOverflow.ellipsis,
                        style: Ds.valueDim,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            GhostIconButton(
              icon: Icons.add_rounded,
              tooltip: 'Add property track',
              size: 20,
              iconSize: 13,
              onTap: () => _showTrackMenu(row),
            ),
            const SizedBox(width: 6),
          ],
        ),
      ),
      if (!collapsed)
        for (final track in anim.tracks)
          SizedBox(
            height: 22,
            child: Padding(
              padding: const EdgeInsets.only(left: 34),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  TimelineController.propertyLabel(track.property),
                  style: Ds.tiny.copyWith(color: Ds.textTertiary),
                ),
              ),
            ),
          ),
      const SizedBox(height: 4),
    ];
  }

  Future<void> _showTrackMenu(ClipRow row) async {
    final existing = row.anim.tracks.map((t) => t.property).toSet();
    final RenderBox box = context.findRenderObject()! as RenderBox;
    final picked = await showDsMenu<String>(
      context: context,
      position: box.localToGlobal(Offset(kLabelsWidth - 30, 90)),
      entries: [
        const MenuEntry('hdr', 'Keyframe at playhead', enabled: false),
        const MenuBreak(),
        // Tracked properties get another frame; untracked ones offer to
        // start a track seeded with the element's current value.
        for (final p in TimelineController.numericProperties)
          existing.contains(p)
              ? MenuEntry('kf:$p', TimelineController.propertyLabel(p),
                  icon: Icons.key_outlined)
              : MenuEntry(
                  'track:$p',
                  '${TimelineController.propertyLabel(p)} — new track',
                  icon: Icons.add_chart_rounded),
        for (final p in TimelineController.colorProperties)
          existing.contains(p)
              ? MenuEntry('kf:$p', TimelineController.propertyLabel(p),
                  icon: Icons.key_outlined)
              : MenuEntry(
                  'track:$p',
                  '${TimelineController.propertyLabel(p)} — new track',
                  icon: Icons.add_chart_rounded),
      ],
    );
    if (picked == null || !mounted) return;
    if (picked.startsWith('track:')) {
      c.addTrack(row.anim.id, picked.substring(6));
    } else if (picked.startsWith('kf:')) {
      c.addKeyframeAt(row.anim.id, picked.substring(3), c.playheadMs);
    }
  }

  // ---------------------------------------------------------------- lanes

  List<Widget> _laneWidgets(List<ClipRow> rows) {
    final widgets = <Widget>[];
    var y = 4.0;
    for (final row in rows) {
      final anim = row.anim;
      final absStart = row.absStartMs.toDouble();
      final x0 = xForMs(absStart);
      final w = math.max(anim.durationMs * c.pxPerMs, 16.0);

      widgets.add(Positioned(
        left: 0,
        right: 0,
        top: y,
        height: 26,
        child: _ClipBar(
          x0: x0,
          width: w,
          elementId: anim.targetElementId,
          label: widget.labelFor(anim.targetElementId),
          selected: c.selectedAnimId == anim.id,
          onSelect: () =>
              widget.onSelectElement?.call(anim.targetElementId),
          onMoveDx: (dx) => c.moveClip(anim.id, absStart + dx / c.pxPerMs),
          onResizeDx: (dx) =>
              c.resizeClip(anim.id, anim.durationMs + dx / c.pxPerMs),
        ),
      ));
      y += 30;

      if (_collapsedClips.contains(anim.id)) continue;
      for (final track in anim.tracks) {
        widgets.add(Positioned(
          left: 0,
          top: y,
          height: 22,
          width: contentWidth,
          child: _TrackLane(
            pxPerMs: c.pxPerMs,
            elementId: anim.targetElementId,
            property: track.property,
            keyframes: track.keyframes,
            absOffset: absStart + anim.delayMs,
            selectedKfIndex: c.selectedAnimId == anim.id &&
                    c.selectedProperty == track.property
                ? c.selectedKfIndex
                : null,
            onSelectElement: widget.onSelectElement ??
                (_) {},
            onAddKeyframeAt: (globalMs) =>
                c.addKeyframeAt(anim.id, track.property, globalMs),
            onSelect: (i) => c.selectKeyframe(anim.id, track.property, i),
            onMoveByPx: (i, dxPx) => c.moveKeyframe(
                anim.id,
                track.property,
                i,
                absStart +
                    anim.delayMs +
                    track.keyframes[i].timeMs +
                    dxPx / c.pxPerMs),
            onContext: (i, position) =>
                _keyframeMenu(anim.id, track, i, position),
          ),
        ));
        y += 22;
      }
      y += 4;
    }
    return widgets;
  }

  Future<void> _keyframeMenu(String animId, AnimationTrack track,
      int index, Offset position) async {
    if (index >= track.keyframes.length) return;
    final kf = track.keyframes[index];
    final choice = await showDsMenu<String>(
      context: context,
      position: position,
      entries: [
        MenuEntry('hdr', 'Easing into this frame',
            enabled: false),
        const MenuBreak(),
        for (final curve in [...kBuiltInCurves, ...widget.customCurves])
          MenuEntry('set:${curve.id}',
              kf.easingId == curve.id ? '✓ ${curve.name}' : curve.name),
        const MenuBreak(),
        const MenuEntry('delete', 'Delete keyframe',
            icon: Icons.delete_outline_rounded, danger: true),
      ],
    );
    if (choice == null || !mounted) return;
    if (choice.startsWith('set:')) {
      c.setKeyframeEasing(animId, track.property, index, choice.substring(4));
    } else if (choice == 'delete') {
      c.deleteKeyframe(animId, track.property, index);
    }
  }

  // ---------------------------------------------------- keyframe inspector

  Widget _keyframeInspector() {
    final animId = c.selectedAnimId!;
    final prop = c.selectedProperty!;
    final idx = c.selectedKfIndex!;
    final row = c.rows().where((r) => r.anim.id == animId).firstOrNull;
    if (row == null) return const SizedBox.shrink();
    final anim = row.anim;
    final track = c.trackOf(anim, prop);
    if (track == null || idx >= track.keyframes.length) {
      return const SizedBox.shrink();
    }
    final kf = track.keyframes[idx];
    final absTime = row.absStartMs + kf.timeMs;
    final isColor = kf.colorHex != null || prop == 'fillColor';

    return SizedBox(
      height: 46,
      child: Row(
        children: [
          const SizedBox(width: 12),
          Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: Ds.accent,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          ),
          const SizedBox(width: 9),
          Text('${TimelineController.propertyLabel(prop)} · frame ${idx + 1}',
              style: Ds.valueDim),
          const SizedBox(width: 18),
          SizedBox(
            width: 96,
            child: NumberField(
              prefix: 't',
              suffix: 'ms',
              min: 0,
              max: anim.durationMs.toDouble(),
              value: kf.timeMs,
              onChanged: (v) => c.setKeyframeTime(animId, prop, idx, v),
            ),
          ),
          const SizedBox(width: 8),
          if (!isColor)
            SizedBox(
              width: 110,
              child: NumberField(
                prefix: 'v',
                pixelsPerUnit: 0.25,
                value: kf.value,
                onChanged: (v) => c.setKeyframeNumber(animId, prop, idx, v),
              ),
            )
          else
            _ColorKeyButton(
              hex: kf.colorHex ?? '#FFFFFF',
              onChanged: (hex) => c.setKeyframeColor(animId, prop, idx, hex),
            ),
          const SizedBox(width: 8),
          SizedBox(
            width: 150,
            child: SelectField<String>(
              dense: true,
              tooltip: 'Easing into this frame',
              value: kf.easingId,
              options: [
                for (final curve in [...kBuiltInCurves, ...widget.customCurves])
                  (curve.id, curve.name),
              ],
              onChanged: (id) => c.setKeyframeEasing(animId, prop, idx, id),
            ),
          ),
          const Spacer(),
          Text('at ${(absTime / 1000).toStringAsFixed(2)}s',
              style: Ds.tiny.copyWith(color: Ds.textTertiary)),
          const SizedBox(width: 6),
          GhostIconButton(
            icon: Icons.delete_outline_rounded,
            tooltip: 'Delete keyframe',
            danger: true,
            onTap: () => c.deleteKeyframe(animId, prop, idx),
          ),
          const SizedBox(width: 10),
        ],
      ),
    );
  }
}

// ==================================================================== parts

class _ClipBar extends StatefulWidget {
  final double x0;
  final double width;
  final String elementId;
  final String label;
  final bool selected;
  final VoidCallback onSelect;
  final ValueChanged<double> onMoveDx;
  final ValueChanged<double> onResizeDx;

  const _ClipBar({
    required this.x0,
    required this.width,
    required this.elementId,
    required this.label,
    required this.selected,
    required this.onSelect,
    required this.onMoveDx,
    required this.onResizeDx,
  });

  @override
  State<_ClipBar> createState() => _ClipBarState();
}

class _ClipBarState extends State<_ClipBar> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: widget.x0,
          width: widget.width,
          top: 2,
          height: 22,
          child: MouseRegion(
            cursor: SystemMouseCursors.move,
            onEnter: (_) => setState(() => _hover = true),
            onExit: (_) => setState(() => _hover = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onSelect,
              onHorizontalDragStart: (_) => widget.onSelect(),
              onHorizontalDragUpdate: (d) => widget.onMoveDx(d.delta.dx),
              child: Container(
                decoration: BoxDecoration(
                  color: widget.selected
                      ? Ds.accentSoft
                      : _hover
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(Ds.rSm),
                  border: Border.all(
                    color: widget.selected ? Ds.accent : Ds.hairline,
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 7),
                alignment: Alignment.centerLeft,
                child: Text(
                  widget.label,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: Ds.family,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: widget.selected ? Ds.accent : Ds.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: widget.x0 + widget.width - 5,
          top: 4,
          width: 9,
          height: 18,
          child: MouseRegion(
            cursor: SystemMouseCursors.resizeLeftRight,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (d) => widget.onResizeDx(d.delta.dx),
              child: Center(
                child: Container(
                  width: 3,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Ds.hairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TrackLane extends StatelessWidget {
  final double pxPerMs;
  final String elementId;
  final String property;
  final List<Keyframe> keyframes;
  final double absOffset;
  final int? selectedKfIndex;
  final ValueChanged<String> onSelectElement;
  final ValueChanged<double> onAddKeyframeAt;
  final ValueChanged<int> onSelect;
  final void Function(int index, double dxPx) onMoveByPx;
  final void Function(int index, Offset position) onContext;

  static const double kPad = 14;

  const _TrackLane({
    required this.pxPerMs,
    required this.elementId,
    required this.property,
    required this.keyframes,
    required this.absOffset,
    required this.selectedKfIndex,
    required this.onSelectElement,
    required this.onAddKeyframeAt,
    required this.onSelect,
    required this.onMoveByPx,
    required this.onContext,
  });

  /// Frames that share a timestamp (possible in decks saved before the
  /// epsilon rule) would stack perfectly and bury each other; nudging each
  /// tied frame 5px right keeps every diamond reachable.
  double _tieShift(int index) {
    var shift = 0.0;
    for (var j = 0; j < index; j++) {
      if ((keyframes[j].timeMs - keyframes[index].timeMs).abs() < 0.01) {
        shift += 5;
      }
    }
    return shift;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Baseline strip behind the frames.
        Positioned.fill(
          child: Center(
            child: Container(
              height: 1,
              color: Colors.white.withValues(alpha: 0.05),
            ),
          ),
        ),
        // Double-click bed adds a frame at that moment.
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTapDown: (d) =>
                onAddKeyframeAt(((d.localPosition.dx - kPad) / pxPerMs)),
            onDoubleTap: () {},
            child: const SizedBox.expand(),
          ),
        ),
        for (var i = 0; i < keyframes.length; i++)
          Positioned(
            left: kPad +
                (absOffset + keyframes[i].timeMs) * pxPerMs -
                5 +
                _tieShift(i),
            top: 5,
            width: 11,
            height: 11,
            child: _Diamond(
              index: i,
              selected: selectedKfIndex == i,
              onSelect: () => onSelect(i),
              onDragStart: () => onSelectElement(elementId),
              onMoveByPx: (dx) => onMoveByPx(i, dx),
              onContext: (pos) => onContext(i, pos),
            ),
          ),
      ],
    );
  }
}

class _Diamond extends StatefulWidget {
  final int index;
  final bool selected;
  final VoidCallback onSelect;

  /// Fired when a drag begins so the owning clip's element becomes the
  /// canvas selection and the scene previews the pose under the playhead.
  final VoidCallback? onDragStart;
  final ValueChanged<double> onMoveByPx;
  final void Function(Offset) onContext;

  const _Diamond({
    required this.index,
    required this.selected,
    required this.onSelect,
    this.onDragStart,
    required this.onMoveByPx,
    required this.onContext,
  });

  @override
  State<_Diamond> createState() => _DiamondState();
}

class _DiamondState extends State<_Diamond> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onSelect,
        onSecondaryTapUp: (d) => widget.onContext(d.globalPosition),
        onHorizontalDragStart: (_) => widget.onDragStart?.call(),
        onHorizontalDragUpdate: (d) => widget.onMoveByPx(d.delta.dx),
        child: Center(
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 7.5,
              height: 7.5,
              decoration: BoxDecoration(
                color: widget.selected
                    ? Ds.accent
                    : _hover
                        ? Colors.white
                        : const Color(0xFFDDDDDD),
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  final double pad;
  final double pxPerMs;
  final double playheadX;
  final double totalMs;
  final double step;

  _RulerPainter({
    required this.pad,
    required this.pxPerMs,
    required this.playheadX,
    required this.totalMs,
    required this.step,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = 1;
    final labelStyle = TextStyle(
      fontFamily: 'Inter',
      fontSize: 9,
      fontWeight: FontWeight.w500,
      color: Colors.white.withValues(alpha: 0.42),
    );

    for (double ms = 0; ms <= totalMs + step; ms += step) {
      final x = pad + ms * pxPerMs;
      if (x > size.width + 30) break;
      canvas.drawLine(
          Offset(x, size.height - 6), Offset(x, size.height), tickPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: _label(ms),
          style: labelStyle,
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x + 3, 3));
    }

    final path = Path()
      ..moveTo(playheadX - 5, 0)
      ..lineTo(playheadX + 5, 0)
      ..lineTo(playheadX, 9)
      ..close();
    canvas.drawPath(path, Paint()..color = Ds.accent);
    canvas.drawLine(
      Offset(playheadX, 9),
      Offset(playheadX, size.height),
      Paint()
        ..color = Ds.accent.withValues(alpha: 0.7)
        ..strokeWidth = 1,
    );
  }

  String _label(double ms) {
    if (ms >= 1000 && ms % 1000 == 0) return '${(ms / 1000).round()}s';
    if (ms >= 1000) return '${(ms / 1000).toStringAsFixed(1)}s';
    return '${ms.round()}';
  }

  @override
  bool shouldRepaint(covariant _RulerPainter old) =>
      old.playheadX != playheadX ||
      old.pxPerMs != pxPerMs ||
      old.step != step ||
      old.totalMs != totalMs;
}

class _GridPainter extends CustomPainter {
  final double pad;
  final double pxPerMs;
  final double playheadX;
  final double step;

  _GridPainter({
    required this.pad,
    required this.pxPerMs,
    required this.playheadX,
    required this.step,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.035)
      ..strokeWidth = 1;
    for (double x = pad; x < size.width + 30; x += step * pxPerMs) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    canvas.drawLine(
      Offset(playheadX, 0),
      Offset(playheadX, size.height),
      Paint()..color = Ds.accent.withValues(alpha: 0.55),
    );
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) =>
      old.playheadX != playheadX || old.pxPerMs != pxPerMs || old.step != step;
}

/// Color keyframe value editor: swatch + wheel dialog reuse.
class _ColorKeyButton extends StatelessWidget {
  final String hex;
  final ValueChanged<String> onChanged;

  const _ColorKeyButton({required this.hex, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Ds.raised,
        borderRadius: BorderRadius.circular(Ds.rSm),
      ),
      child: Row(
        children: [
          ColorField(compact: true, colorHex: hex, onChanged: onChanged),
          const SizedBox(width: 7),
          Text('#${hex.replaceAll('#', '').toUpperCase()}',
              style: Ds.valueDim),
        ],
      ),
    );
  }
}
