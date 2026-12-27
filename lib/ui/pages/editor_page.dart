import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, Ticker;
import 'package:flutter/services.dart';
import 'package:file_selector/file_selector.dart';
import 'package:slide/core/config/app_shortcuts.dart';
import 'package:slide/core/branding/app_identity.dart';
import 'package:slide/core/services/canvas_color_sampler.dart';
import 'package:slide/core/services/deck_bundle_codec.dart';
import 'package:slide/core/services/deck_clipboard.dart';
import 'package:slide/core/services/deck_format_detector.dart';
import 'package:slide/core/services/document_storage.dart';
import 'package:slide/core/services/font_library_service.dart';
import 'package:slide/core/services/font_preferences_service.dart';
import 'package:pdfrx/pdfrx.dart' as pfx;
import 'package:slide/core/services/pdf_segmentation_service.dart';
import 'package:slide/core/services/pdf_service.dart';
import 'package:slide/core/services/recent_decks_store.dart';
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/document/models/animation_presets.dart';
import 'package:slide/document/models/deck_manifest.dart';
import 'package:slide/document/templates/deck_template.dart';
import 'package:slide/ooxml/ooxml.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/media_element.dart';
import 'package:slide/document/models/keyframe.dart';
import 'package:slide/document/models/pen_element.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/document/models/element_copy.dart';
import 'package:slide/ui/components/element_widget.dart';import 'package:slide/ui/components/alignment_toolbar.dart';
import 'package:slide/ui/components/app_title_bar.dart';
import 'package:slide/core/services/settings_service.dart';
import 'package:slide/ui/components/left_sidebar.dart';
import 'package:slide/ui/components/sidebar/sidebar_data.dart';
import 'package:slide/ui/components/right_inspector/animate_tab.dart'
    show AnimateCallbacks;
import 'package:slide/ui/components/right_inspector/design_tab.dart'
    show InspectorActions;
import 'package:slide/ui/components/right_inspector/inspector_panel.dart';
import 'package:slide/ui/components/timeline/timeline_panel.dart';
import 'package:slide/ui/components/curve_manager_dialog.dart';
import 'package:slide/ui/components/diagnostics_hud.dart';
import 'package:slide/ui/components/editor/tool_dock.dart';
import 'package:slide/ui/components/insert_defaults.dart';
import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/deck/slide_size.dart';
import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/slide_timeline.dart';
import 'package:slide/ui/components/eyedropper_overlay.dart';
import 'package:slide/ui/components/zoom_hud.dart';
import 'package:slide/ui/controllers/chrome_visibility.dart';
import 'package:slide/ui/controllers/editor_history.dart';
import 'package:slide/ui/controllers/element_placement.dart';
import 'package:slide/ui/controllers/element_alignment.dart';
import 'package:slide/ui/controllers/canvas_tool.dart';
import 'package:slide/ui/controllers/timeline_controller.dart';
import 'package:slide/ui/pages/presentation_page.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:window_manager/window_manager.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({super.key, this.initialPath, this.initialTemplateId});

  /// Deck to open on launch; null starts a fresh untitled presentation.
  final String? initialPath;

  /// Template to seed a new deck with when [initialPath] is null. Null falls
  /// back to a single blank slide.
  final String? initialTemplateId;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage>
    with WindowListener, SingleTickerProviderStateMixin {
  final DocumentStorage _documentStorage = const DocumentStorage();
  final DeckBundleCodec _deckCodec = DeckBundleCodec();
  final SettingsService _settings = SettingsService.instance;
  late final String _filePath =
      widget.initialPath ?? _defaultDeckPath();
  final GlobalKey _canvasRepaintKey = GlobalKey();

  /// Suppresses selection chrome for a thumbnail capture without touching the
  /// selection model.
  final ChromeVisibility _chromeVisibility = ChromeVisibility();

  /// Bumped when a thumbnail lands, so the slide strip repaints without the
  /// whole editor rebuilding.
  final ValueNotifier<int> _slideStripRevision = ValueNotifier<int>(0);

  /// The scroll/zoom viewport box, used by zoom-to-fit math.
  final GlobalKey _viewportKey = GlobalKey();
  Timer? _previewDebounceTimer;
  Timer? _autosaveTimer;
  bool _capturingPreview = false;
  DeckSaveMode _lastDeckSaveMode = DeckSaveMode.full;
  bool _isUntitledDeck = false;

  /// True once the document differs from the last saved copy.
  bool get _hasUnsavedChanges {
    if (_presentation == null || _savedModificationVersion == null) return false;
    return _modificationVersion != _savedModificationVersion;
  }

  Presentation? _presentation;
  Slide? _currentSlide;
  final Set<String> _selectedElementIds = {};
  Offset? _dragStartGlobalPosition;
  Offset? _marqueeStart;
  Offset? _marqueeCurrent;
  bool _isLeftOpen = true;
  bool _isInspectorOpen = true;
  final FocusNode _canvasFocusNode = FocusNode();
  final TransformationController _zoomController = TransformationController();
  int? _middleMousePanId;
  Offset? _middleMousePanLast;

  // Timeline playback.
  late final TimelineController _timeline = TimelineController(
    slideOf: () => _currentSlide,
    mutate: _mutate,
    elementOf: (id) =>
        _currentSlide?.elements.where((e) => e.id == id).firstOrNull,
  );
  // Created eagerly in initState: a lazily-evaluated late final would first
  // run inside dispose(), where looking up the TickerMode ancestor is illegal.
  late final Ticker _ticker;
  double? _lastTickMs;

  void _onTimelineTick(Duration elapsed) {
    if (!_timeline.playing) return;
    final nowMs = elapsed.inMicroseconds / 1000;
    final last = _lastTickMs ?? nowMs;
    _lastTickMs = nowMs;
    final delta = (nowMs - last).clamp(0.0, 120.0);
    _timeline.tick(delta);
  }

  /// While the timeline is visible the canvas composes the animation state
  /// at the playhead — moving the ruler previews the motion without
  /// pressing play. Playback/scrub are just special cases of that.
  double? get _previewTimeMs =>
      _timeline.visible ? _timeline.playheadMs : null;

  /// True while the motion itself is running or being scrubbed; used to
  /// gate thumbnail capture (which must shoot the resting scene).
  bool get _motionBusy => _timeline.playing || _timeline.scrubbing;

  void _maybeStartMiddleMousePan(PointerDownEvent event) {
    if (event.buttons == kMiddleMouseButton) {
      _middleMousePanId = event.pointer;
      _middleMousePanLast = event.position;
    }
  }

  void _updateMiddleMousePan(PointerMoveEvent event) {
    if (_middleMousePanId != event.pointer || _middleMousePanLast == null) return;
    final delta = event.position - _middleMousePanLast!;
    _middleMousePanLast = event.position;
    final current = _zoomController.value;
    _zoomController.value = current.clone()
      ..translateByDouble(delta.dx, delta.dy, 0, 1);
  }

  CanvasColorSampler? _activeColorSampler;
  String? _colorPickElementId;
  bool _colorPickIsStroke = false;
  final EditorHistory _history = EditorHistory();
  CanvasTool _activeTool = CanvasTool.select;
  Offset? _creationStart;
  Offset? _creationCurrent;
  String? _creatingElementId;
  final List<double> _penPoints = [];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTimelineTick);
    windowManager.addListener(this);
    _timeline.addListener(_onTimelineChanged);
    _preventWindowCloseWhileDirty();
    // Seed session defaults from persisted settings.
    _settings.load();
    _timeline.autoKeyEnabled = _settings.autoKeyDefault;
    if (_settings.defaultSaveMode == 'light') {
      _lastDeckSaveMode = DeckSaveMode.light;
    }
    _restartAutosaveTimer();
    // Launching the editor always starts a clean, untitled presentation;
    // decks come in through the home screen or File > Open.
    if (widget.initialPath != null) {
      _openFromDisk();
    } else {
      _startFreshPresentation(useInitialTemplate: true);
    }
  }

  void _restartAutosaveTimer() {
    _autosaveTimer?.cancel();
    if (!_settings.autosaveEnabled) return;
    _autosaveTimer = Timer.periodic(
      Duration(seconds: _settings.autosaveIntervalSeconds),
      (_) => _autosaveTick(),
    );
  }

  /// Periodic crash safety net: quietly writes the deck while it differs
  /// from the last saved copy. Pauses during live motion (playback/scrub)
  /// and thumbnail capture, but a parked playhead is fair game.
  Future<void> _autosaveTick() async {
    if (!_hasUnsavedChanges || _isUntitledDeck || !mounted) return;
    if (_motionBusy || _capturingPreview) return;
    await _writeDeck(_lastDeckSaveMode, quiet: true);
  }

  /// Starts/stop the ticker as playback toggles from anywhere.
  void _onTimelineChanged() {
    if (_timeline.playing && !_ticker.isActive) {
      _lastTickMs = null;
      _ticker.start();
    } else if (!_timeline.playing && _ticker.isActive) {
      _ticker.stop();
      _lastTickMs = null;
    }
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    windowManager.removeListener(this);
    _ticker.dispose();
    _previewDebounceTimer?.cancel();
    _canvasFocusNode.dispose();
    _zoomController.dispose();
    _timeline.dispose();
    _chromeVisibility.dispose();
    _slideStripRevision.dispose();
    super.dispose();
  }

  /// True while a nested auto-keyframe write is running inside [_mutate];
  /// those writes are covered by the outer mutation's history entry.
  bool _inAutoKeyWrite = false;

  void _mutate(VoidCallback mutation, {String? coalesceKey}) {
    // A nested call is an auto-keyframe write inside an outer mutation; it
    // must not snapshot, re-keyframe, or record its own history entry — the
    // outer capture covers it so one undo step reverts pose and keyframes.
    final nested = _inAutoKeyWrite;
    final before = nested ? null : _autoKeySnapshot();
    setState(mutation);
    _modificationVersion++;
    if (!nested) {
      _learnDuplicateOffsets();
      _inAutoKeyWrite = true;
      try {
        _maybeAutoKeyframe(before);
      } finally {
        _inAutoKeyWrite = false;
      }
    }
    if (_presentation != null && !nested) {
      _history.capture(_presentation!, coalesceKey: coalesceKey);
    }
  }

  /// Monotonic counter incremented on every `_mutate` so the dirty check is
  /// O(1) instead of serialising the full deck with `jsonEncode`.
  int _modificationVersion = 0;
  int? _savedModificationVersion;

  /// Predictive duplication: when an element that was just duplicated gets
  /// moved, remember that displacement as the repeat offset for Ctrl+D.
  void _learnDuplicateOffsets() {
    if (_dupBaselines.isEmpty || _currentSlide == null) return;
    for (final entry in _dupBaselines.entries.toList()) {
      final el = _currentSlide!.elements
          .where((e) => e.id == entry.key)
          .firstOrNull;
      if (el == null) {
        // Deleted before ever moving: drop the baseline.
        _dupBaselines.remove(entry.key);
        continue;
      }
      final dx = el.boundingBox[0] - entry.value[0];
      final dy = el.boundingBox[1] - entry.value[1];
      if (dx * dx + dy * dy > 4) {
        _lastDupOffset = [dx, dy];
        _dupBaselines.remove(entry.key);
      }
    }
  }

  /// Elements eligible for auto-keyframing, or null while the keyframe bar
  /// is closed or the scene is playing/scrubbing (edits are impossible then,
  /// and preview ticks must never be mistaken for pose changes).
  Map<String, Element>? _autoKeySnapshot() {
    if (!_timeline.visible || _timeline.playing || _timeline.scrubbing) {
      return null;
    }
    final slide = _currentSlide;
    if (slide == null) return null;
    return {for (final e in slide.elements) e.id: e};
  }

  /// Diffs element poses across a mutation and hands every changed element
  /// to the timeline so tracked properties get keyframed under the playhead.
  void _maybeAutoKeyframe(Map<String, Element>? before) {
    if (before == null) return;
    final after = _autoKeySnapshot();
    if (after == null) return;
    for (final entry in after.entries) {
      final changed = TimelineController.changedAnimatableProperties(
          before[entry.key], entry.value);
      if (changed.isNotEmpty) _timeline.elementEdited(entry.key, changed);
    }
  }

  void _alignSelectedElements(AlignMode mode) {
    if (_currentSlide == null || _selectedElementIds.length < 2) return;
    final List<Element> targets = _currentSlide!.elements
        .where((element) => _selectedElementIds.contains(element.id))
        .toList();
    if (targets.length < 2) return;

    final List<Element> aligned = computeAlignedElements(targets, mode);
    _mutate(() {
      for (final Element element in aligned) {
        _currentSlide!.updateElement(element);
      }
    }, coalesceKey: 'align');
    _scheduleSlidePreviewCapture();
  }

  void _undoLastChange() {
    final PresentationSnapshot? snapshot = _history.undo();
    if (snapshot == null) return;
    _restoreSnapshot(snapshot);
  }

  void _redoLastChange() {
    final PresentationSnapshot? snapshot = _history.redo();
    if (snapshot == null) return;
    _restoreSnapshot(snapshot);
  }

  void _restoreSnapshot(PresentationSnapshot snapshot) {
    final String currentSlideId = _currentSlide?.id ?? '';
    setState(() {
      _presentation = snapshot.parse();
      _currentSlide = _presentation!.slides.firstWhere(
        (slide) => slide.id == currentSlideId,
        orElse: () => _presentation!.slides.first,
      );
      _selectedElementIds.removeWhere(
        (id) => _currentSlide!.elements.every((element) => element.id != id),
      );
    });
    _history.notifyExternalRestore();
    _scheduleSlidePreviewCapture();
  }

  Map<ShortcutActivator, VoidCallback> _shortcutBindings() {
    VoidCallback guard(VoidCallback action) => () {
          if (_isTextInputActive()) return;
          action();
        };
    return {
      for (final entry in AppShortcuts.toolActions.entries)
        AppShortcuts.plain(entry.value):
            guard(() => _switchToolByName(entry.key)),
      for (final action in ['group'])
        for (final a in AppShortcuts.activators(action))
          a: guard(_groupSelectedElements),
      for (final a in AppShortcuts.activators('ungroup', shift: true))
        a: guard(_ungroupSelectedElements),
      for (final a in AppShortcuts.activators('save')) a: guard(_savePresentation),
      for (final a in AppShortcuts.activators('undo')) a: guard(_undoLastChange),
      for (final a in [
        ...AppShortcuts.activators('redo'),
        SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true),
        SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true),
      ])
        a: guard(_redoLastChange),
      for (final a in AppShortcuts.activators('duplicate'))
        a: guard(_duplicateSelectedElements),
      for (final a in AppShortcuts.activators('copy')) a: guard(_copySelectedElements),
      for (final a in AppShortcuts.activators('paste')) a: guard(_pasteElements),
      for (final a in AppShortcuts.activators('present')) a: guard(_startPresentation),
      SingleActivator(LogicalKeyboardKey.tab):
          guard(() => _cycleSelection(1)),
      const SingleActivator(LogicalKeyboardKey.tab, shift: true):
          guard(() => _cycleSelection(-1)),
      for (final a in AppShortcuts.activators('selectAll'))
        a: guard(_selectAllElements),
      SingleActivator(LogicalKeyboardKey.f2): guard(_renameSelectedElement),
      for (final a in AppShortcuts.activators('newSlide'))
        a: guard(_addNewSlide),
      for (final a in AppShortcuts.activators('duplicateSlide'))
        a: guard(_duplicateCurrentSlide),
      for (final a in [
        SingleActivator(LogicalKeyboardKey.equal, control: true),
        SingleActivator(LogicalKeyboardKey.equal, meta: true),
        SingleActivator(LogicalKeyboardKey.add, control: true),
      ])
        a: guard(() => _zoomBy(1.25)),
      for (final a in [
        SingleActivator(LogicalKeyboardKey.minus, control: true),
        SingleActivator(LogicalKeyboardKey.minus, meta: true),
        SingleActivator(LogicalKeyboardKey.numpadSubtract, control: true),
      ])
        a: guard(() => _zoomBy(1 / 1.25)),
      for (final a in [
        SingleActivator(LogicalKeyboardKey.digit0, control: true),
        SingleActivator(LogicalKeyboardKey.digit0, meta: true),
      ])
        a: guard(_zoomTo100),
      for (final a in [
        SingleActivator(LogicalKeyboardKey.digit1, control: true),
        SingleActivator(LogicalKeyboardKey.digit1, meta: true),
      ])
        a: guard(_zoomToFit),
      const SingleActivator(LogicalKeyboardKey.backslash, control: true):
          guard(_toggleTimeline),
      const SingleActivator(LogicalKeyboardKey.slash, shift: true):
          guard(_showShortcutSheet),
      SingleActivator(LogicalKeyboardKey.arrowLeft):
          guard(() => _nudgeSelected(-1, 0)),
      SingleActivator(LogicalKeyboardKey.arrowRight):
          guard(() => _nudgeSelected(1, 0)),
      SingleActivator(LogicalKeyboardKey.arrowUp):
          guard(() => _nudgeSelected(0, -1)),
      SingleActivator(LogicalKeyboardKey.arrowDown):
          guard(() => _nudgeSelected(0, 1)),
      const SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true):
          guard(() => _nudgeSelected(-10, 0)),
      const SingleActivator(LogicalKeyboardKey.arrowRight, shift: true):
          guard(() => _nudgeSelected(10, 0)),
      const SingleActivator(LogicalKeyboardKey.arrowUp, shift: true):
          guard(() => _nudgeSelected(0, -10)),
      const SingleActivator(LogicalKeyboardKey.arrowDown, shift: true):
          guard(() => _nudgeSelected(0, 10)),
    };
  }

  /// Handles a dock tool selection.
///
/// Chart and table insert immediately with placeholder content: they are sized
/// by their data, so making the user drag a box first would only create a
/// mis-sized frame to resize afterwards. Everything else waits for a canvas
/// drag.
void _selectCanvasTool(CanvasTool tool) {
  setState(() {
    _activeTool = tool;
    if (!tool.isCreationTool) _resetCreationState();
  });
  if (tool.insertsOnSelect) {
    _insertStructuredElement(tool);
    // The tool has done its job; leaving it armed would make the next click on
    // empty canvas drop a second chart.
    if (mounted) setState(() => _activeTool = CanvasTool.select);
  }
}

/// Inserts a chart or table at the centre of the visible viewport.
void _insertStructuredElement(CanvasTool tool) {
  final slide = _currentSlide;
  if (slide == null) return;
  final stage = _presentation?.slideSize ?? const SlideSize();
  final id = UniqueKey().toString();
  final element = switch (tool) {
    CanvasTool.chart => InsertDefaults.chart(
        id: id,
        type: ChartType.column,
        stage: stage,
      ),
    CanvasTool.table => InsertDefaults.table(id: id, stage: stage),
    _ => null,
  };
  if (element == null) return;

  _mutate(() {
    slide.elements.add(element);
    _selectedElementIds
      ..clear()
      ..add(element.id);
  }, coalesceKey: 'insert-structured');
  _scheduleSlidePreviewCapture();
  _toast(switch (tool) {
    CanvasTool.chart => 'Chart added — edit its data in the inspector',
    CanvasTool.table => 'Table added — edit cells in the inspector',
    _ => 'Added',
  });
}

void _switchToolByName(String toolName) {
    final match = CanvasTool.values.where((t) => t.name == toolName);
    if (match.isEmpty) return;
    final tool = match.first;
    // Repeating a shape-family key cycles its variants (R → O → Y → W…).
    const shapeNames = AppShortcuts.shapeCycle;
    if (_activeTool == tool && _activeTool.isCreationTool) {
      final current = _shapeToolName(_activeTool);
      if (current != null) {
        final next = shapeNames[(shapeNames.indexOf(current) + 1) %
            shapeNames.length];
        setState(() => _activeTool =
            CanvasTool.values.firstWhere((t) => t.name == next));
        return;
      }
    }
    // Routed through the dock handler so a shortcut-selected chart or table
    // inserts itself, exactly as clicking its dock button would.
    _selectCanvasTool(tool);
  }

  String? _shapeToolName(CanvasTool tool) {
    const names = ['rectangle', 'circle', 'triangle', 'star', 'line', 'arrow'];
    for (final n in names) {
      if (tool.name == n) return n;
    }
    return null;
  }

  void _selectAllElements() {
    if (_currentSlide == null || _currentSlide!.elements.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _canvasFocusNode.requestFocus();
    setState(() {
      _selectedElementIds
        ..clear()
        ..addAll(_currentSlide!.elements.map((e) => e.id));
    });
  }

  /// Tab cycles selection through the slide's elements; Shift+Tab reverses.
  void _cycleSelection(int direction) {
    final slide = _currentSlide;
    if (slide == null || slide.elements.isEmpty) return;
    final ids = slide.elements.map((e) => e.id).toList();
    var index = _selectedElementIds.isEmpty
        ? -1
        : ids.indexOf(_selectedElementIds.last);
    index = (index + direction + ids.length) % ids.length;
    setState(() {
      _selectedElementIds
        ..clear()
        ..add(ids[index]);
    });
    _canvasFocusNode.requestFocus();
  }

  Future<void> _renameSelectedElement() async {
    final element = _singleSelection;
    if (element == null || !mounted) return;
    final controller = TextEditingController(text: element.name ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rename layer'),
        content: TextField(
          controller: controller,
          autofocus: true,
          onSubmitted: (v) => Navigator.of(dialogContext).pop(v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text),
              child: const Text('Rename')),
        ],
      ),
    );
    if (name == null || !mounted) return;
    _renameElement(element.id, name.trim());
  }

  // ------------------------------------------------------------------ zoom

  void _zoomBy(double factor) {
    final current = _zoomController.value.getMaxScaleOnAxis();
    _applyZoom(current * factor);
  }

  void _zoomTo100() => _applyZoom(1.0);

  void _applyZoom(double scale) {
    final vp = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (vp == null) return;
    final clamped = scale.clamp(ZoomHud.minScale, ZoomHud.maxScale);
    final tx = (vp.size.width - PresentationPage.stageWidth * clamped) / 2;
    final ty = (vp.size.height - PresentationPage.stageHeight * clamped) / 2;
    _zoomController.value = Matrix4.identity()
      ..translateByDouble(tx, ty, 0, 1)
      ..scaleByDouble(clamped, clamped, 1, 1);
  }

  void _zoomToFit() {
    final vp = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (vp == null) return;
    final availW = math.max(vp.size.width - 80, 100);
    final availH = math.max(vp.size.height - 60, 100);
    final scale =
        math.min(availW / PresentationPage.stageWidth, availH / PresentationPage.stageHeight);
    _applyZoom(scale);
  }

  void _toggleTimeline() {
    setState(() {
      _timeline.toggleVisible();
      if (!_timeline.visible) {
        _ticker.stop();
        _timeline.setPlaying(false);
      }
    });
  }

  void _showShortcutSheet() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 620,
          constraints: const BoxConstraints(maxHeight: 560),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Ds.panel,
            borderRadius: BorderRadius.circular(Ds.rLg),
            border: Border.all(color: Ds.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Keyboard shortcuts', style: Ds.title),
              const SizedBox(height: 4),
              Text('Press ? anytime · Esc closes',
                  style:
                      Ds.tiny.copyWith(color: Ds.textTertiary)),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 26,
                    runSpacing: 14,
                    children: [
                      for (final group in _groupedCheatSheet())
                        SizedBox(
                          width: 270,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(group.$1.toUpperCase(), style: Ds.label),
                              const SizedBox(height: 6),
                              for (final row in group.$2)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 2),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(row.$1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Ds.valueDim),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(row.$2,
                                          style: TextStyle(
                                              fontFamily: Ds.family,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: Ds.accent)),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<(String, List<(String, String)>)> _groupedCheatSheet() {
    final groups = <String, List<(String, String)>>{};
    for (final entry in AppShortcuts.cheatSheet) {
      groups.putIfAbsent(entry.$1, () => []).add((entry.$2, entry.$3));
    }
    return groups.entries.map((e) => (e.key, e.value)).toList();
  }

  KeyEventResult _handleCanvasKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_isTextInputActive()) return KeyEventResult.ignored;
    if (_timeline.visible &&
        event.logicalKey == LogicalKeyboardKey.space) {
      // Animation mode owns Space: play or pause the keyframe bar instead
      // of jumping to the next slide.
      setState(() => _timeline.togglePlay());
      return KeyEventResult.handled;
    }
    if (_timeline.playing &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      // Escape leaves playback first, then falls through to deselect.
      setState(() => _timeline.setPlaying(false));
      return KeyEventResult.handled;
    }
    // Timeline scrubbing keys: frame-step and jump while the bar is open.
    if (_timeline.visible &&
        (event.logicalKey == LogicalKeyboardKey.comma ||
            event.logicalKey == LogicalKeyboardKey.period)) {
      final step = event.logicalKey == LogicalKeyboardKey.comma ? -33.0 : 33.0;
      _timeline.seek(_timeline.playheadMs +
          (HardwareKeyboard.instance.isShiftPressed ? step * 5 : step));
      return KeyEventResult.handled;
    }
    if (_timeline.visible && event.logicalKey == LogicalKeyboardKey.home) {
      _timeline.seek(0);
      return KeyEventResult.handled;
    }
    if (_timeline.visible && event.logicalKey == LogicalKeyboardKey.end) {
      _timeline.seek(_timeline.totalMs.toDouble());
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (_activeTool.isCreationTool) {
        setState(() => _activeTool = CanvasTool.select);
        _resetCreationState();
      }
      _cancelColorPick();
      _deselectAllElements();
      return KeyEventResult.handled;
    }
    // Deletion is reserved for the Delete key: Backspace belongs to text
    // editing and must never remove elements.
    if (event.logicalKey == LogicalKeyboardKey.delete) {
      _deleteSelectedElements();
      return KeyEventResult.handled;
    }
    // Slide paging lives on PageUp/PageDown; arrows are reserved for
    // nudging, Space for timeline playback.
    if (event.logicalKey == LogicalKeyboardKey.pageDown) {
      _goToNextSlide();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.pageUp) {
      _goToPreviousSlide();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _goToNextSlide() {
    if (_presentation == null || _currentSlide == null) return;
    final int index = _presentation!.slides.indexOf(_currentSlide!);
    if (index != -1 && index < _presentation!.slides.length - 1) {
      setState(() {
        _currentSlide = _presentation!.slides[index + 1];
        _selectedElementIds.clear();
      });
    }
  }

  void _goToPreviousSlide() {
    if (_presentation == null || _currentSlide == null) return;
    final int index = _presentation!.slides.indexOf(_currentSlide!);
    if (index > 0) {
      setState(() {
        _currentSlide = _presentation!.slides[index - 1];
        _selectedElementIds.clear();
      });
    }
  }

  Future<void> _startPresentation() async {
    if (_presentation == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => PresentationPage(presentation: _presentation!),
      ),
    );
    if (mounted) _scheduleSlidePreviewCapture();
  }

  bool _isTextInputActive() {
    final BuildContext? focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    bool foundEditable = false;
    focusContext.visitAncestorElements((element) {
      if (element.widget is EditableText) foundEditable = true;
      return !foundEditable;
    });
    // The EditableText itself can own the focus context directly.
    if (!foundEditable && focusContext.widget is EditableText) {
      foundEditable = true;
    }
    return foundEditable;
  }

  Future<void> _startCanvasColorPick(String elementId, bool isStroke) async {
    final CanvasColorSampler? sampler = await CanvasColorSampler.capture(
      _canvasRepaintKey,
    );
    if (sampler == null || !mounted) return;
    setState(() {
      _activeColorSampler = sampler;
      _colorPickElementId = elementId;
      _colorPickIsStroke = isStroke;
    });
  }

  void _applyPickedColor(Color color) {
    final String? elementId = _colorPickElementId;
    final bool isStroke = _colorPickIsStroke;
    _cancelColorPick();
    if (_currentSlide == null || elementId == null) return;
    final int index =
        _currentSlide!.elements.indexWhere((e) => e.id == elementId);
    if (index == -1) return;

    final Element target = _currentSlide!.elements[index];
    final String hex = colorToHex(color);
    late Element updated;
    if (target is TextElement) {
      updated = isStroke
          ? target.copyWith(strokeColorHex: hex)
          : target.copyWith(fillColorHex: hex);
    } else if (target is ImageElement) {
      updated = isStroke
          ? target.copyWith(strokeColorHex: hex)
          : target.copyWith(fillColorHex: hex);
    } else if (target is ShapeElement) {
      updated = isStroke
          ? target.copyWith(strokeColorHex: hex)
          : target.copyWith(fillColorHex: hex);
    } else if (target is GroupElement) {
      updated = isStroke
          ? target.copyWith(strokeColorHex: hex)
          : target.copyWith(fillColorHex: hex);
    } else {
      return;
    }
    _mutate(() => _currentSlide!.updateElement(updated),
        coalesceKey: 'color:$elementId');
    _scheduleSlidePreviewCapture();
  }

  void _cancelColorPick() {
    if (_activeColorSampler == null) return;
    setState(() {
      _activeColorSampler?.dispose();
      _activeColorSampler = null;
      _colorPickElementId = null;
      _colorPickIsStroke = false;
    });
  }

  Future<void> _pickLocalImage(String elementId) async {
    const XTypeGroup imageGroup = XTypeGroup(
      label: 'Images',
      extensions: ['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'],
      mimeTypes: ['image/png', 'image/jpeg', 'image/webp', 'image/gif'],
    );
    final XFile? file;
    try {
      file = await openFile(acceptedTypeGroups: [imageGroup]);
    } catch (error) {
      if (!mounted) return;
      _toast('File dialog failed: $error');
      return;
    }
    if (file == null || _currentSlide == null || !mounted) return;
    final pickedPath = file.path;

    final int index =
        _currentSlide!.elements.indexWhere((e) => e.id == elementId);
    if (index == -1 || _currentSlide!.elements[index] is! ImageElement) return;

    final ImageElement target =
        _currentSlide!.elements[index] as ImageElement;
    _mutate(() {
      _currentSlide!.updateElement(
        target.copyWith(
          imageUrl: pickedPath,
          imageSource: ImageSource.file,
        ),
      );
    }, coalesceKey: 'image-file:$elementId');
    _scheduleSlidePreviewCapture();
  }

  Future<void> _addImageFromDisk() async {
    // GTK portals reject bare extension filters, so advertise mime types too.
    const XTypeGroup imageGroup = XTypeGroup(
      label: 'Images',
      extensions: ['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'],
      mimeTypes: ['image/png', 'image/jpeg', 'image/webp', 'image/gif'],
    );
    XFile? file;
    try {
      file = await openFile(acceptedTypeGroups: [imageGroup]);
    } catch (error) {
      if (!mounted) return;
      _toast('File dialog failed: $error');
      return;
    }
    if (file == null || !mounted || _currentSlide == null) return;
    final pickedPath = file.path;

    // Read the intrinsic size so a portrait photo does not arrive stretched
    // into the landscape default box.
    final natural = await _decodeImageSize(File(pickedPath));
    if (!mounted || _currentSlide == null) return;

    _insertElement(
      (box) => ImageElement(
        id: UniqueKey().toString(),
        imageUrl: pickedPath,
        imageSource: ImageSource.file,
        boundingBox: box,
      ),
      naturalSize: natural,
    );
  }

  /// Reads an image's pixel dimensions without keeping the decoded frame.
  ///
  /// Decoded at a small target size: only the aspect ratio is needed, and
  /// decoding a 6000px photo at full size to measure it would spike memory for
  /// no benefit.
  Future<({double width, double height})?> _decodeImageSize(File file) async {
    try {
      final bytes = await file.readAsBytes();
      final descriptor = await ui.ImageDescriptor.encoded(
        await ui.ImmutableBuffer.fromUint8List(bytes),
      );
      final size = (
        width: descriptor.width.toDouble(),
        height: descriptor.height.toDouble(),
      );
      descriptor.dispose();
      return size;
    } on Object {
      // An unreadable header just means the default aspect is used.
      return null;
    }
  }

  /// Adds an element built by [build], positioned by [ElementPlacement].
  ///
  /// Every insertion path routes through here so a new element lands where the
  /// user is looking, sized to the stage, cascaded off anything already at that
  /// spot, and clamped inside the slide.
  void _insertElement(
    Element Function(List<double> box) build, {
    ({double width, double height})? naturalSize,
    ({double x, double y})? anchor,
    bool isText = false,
  }) {
    final slide = _currentSlide;
    if (slide == null) return;

    final target = anchor ?? _viewportCenterInStage();
    final firstPass = isText
        ? ElementPlacement.textBoxFor(
            stageWidth: PresentationPage.stageWidth,
            stageHeight: PresentationPage.stageHeight,
            anchor: target,
          )
        : ElementPlacement.boxFor(
            stageWidth: PresentationPage.stageWidth,
            stageHeight: PresentationPage.stageHeight,
            naturalSize: naturalSize,
            anchor: target,
          );

    final cascade = ElementPlacement.cascadeIndexFor(
      slide.elements,
      left: firstPass[0],
      top: firstPass[1],
    );

    final box = isText
        ? ElementPlacement.textBoxFor(
            stageWidth: PresentationPage.stageWidth,
            stageHeight: PresentationPage.stageHeight,
            anchor: target,
            cascadeIndex: cascade,
          )
        : ElementPlacement.boxFor(
            stageWidth: PresentationPage.stageWidth,
            stageHeight: PresentationPage.stageHeight,
            naturalSize: naturalSize,
            anchor: target,
            cascadeIndex: cascade,
          );

    final element = build(box);
    _mutate(() {
      slide.elements.add(element);
      _selectedElementIds
        ..clear()
        ..add(element.id);
    }, coalesceKey: 'add-element');
    _scheduleSlidePreviewCapture();
  }

  /// Centre of the visible canvas area, in stage coordinates.
  ///
  /// Insertion used to always target the stage centre, which drops an element
  /// off-screen when the user has panned or zoomed into a corner. This asks the
  /// viewport where it is actually looking.
  ({double x, double y}) _viewportCenterInStage() {
    final viewport =
        _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    final stage =
        _canvasRepaintKey.currentContext?.findRenderObject() as RenderBox?;

    if (viewport == null || stage == null) {
      return (
        x: PresentationPage.stageWidth / 2,
        y: PresentationPage.stageHeight / 2,
      );
    }

    final viewportCentreGlobal =
        viewport.localToGlobal(viewport.size.center(Offset.zero));
    final local = stage.globalToLocal(viewportCentreGlobal);

    return (
      x: local.dx.clamp(0.0, PresentationPage.stageWidth),
      y: local.dy.clamp(0.0, PresentationPage.stageHeight),
    );
  }

  Future<void> _addImageFromUrl() async {
    final controller = TextEditingController(text: 'https://');
    final String? url = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Insert image from URL'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration:
                const InputDecoration(hintText: 'https://example.com/photo.jpg'),
            onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(controller.text),
              child: const Text('Insert'),
            ),
          ],
        );
      },
    );
    if (url == null || url.trim().isEmpty || !Uri.tryParse(url.trim())!.hasScheme) return;
    if (_currentSlide == null) return;

    // A remote image's size is unknown until it loads, so the placement falls
    // back to the stage-fraction default rather than guessing an aspect.
    _insertElement(
      (box) => ImageElement(
        id: UniqueKey().toString(),
        imageUrl: url.trim(),
        imageSource: ImageSource.network,
        boundingBox: box,
      ),
    );
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _scheduleSlidePreviewCapture() {
    _previewDebounceTimer?.cancel();
    _previewDebounceTimer = Timer(const Duration(seconds: 2), () async {
      await _captureSlidePreview();
    });
  }

  /// Snapshots the canvas for the slide strip.
  ///
  /// Selection chrome is suppressed through [_chromeVisibility] rather than by
  /// clearing the selection. The old approach emptied `_selectedElementIds`,
  /// waited 220ms, shot the frame, then restored it: two whole-page rebuilds and
  /// a visible flicker on every autosave-triggered capture. Toggling the
  /// notifier rebuilds only the handful of chrome widgets listening to it, and
  /// one frame is enough because the change is synchronous.
  ///
  /// Never runs mid-playback: the thumbnail must capture the resting scene.
  Future<void> _captureSlidePreview() async {
    if (_currentSlide == null ||
        _capturingPreview ||
        // While the keyframe bar is open the stage may show an animated
        // pose rather than the resting scene — never shoot then.
        _timeline.visible) {
      return;
    }
    _capturingPreview = true;
    try {
      await _chromeVisibility.suppressDuring(() async {
        // One frame for the chrome-free tree to reach the raster cache.
        await _nextFrame();
        if (!mounted) return;

        final RenderRepaintBoundary? boundary = _canvasRepaintKey.currentContext
            ?.findRenderObject() as RenderRepaintBoundary?;
        if (boundary == null) return;

        final ui.Image image = await boundary.toImage(
          pixelRatio: _thumbnailPixelRatio(),
        );
        try {
          final ByteData? byteData =
              await image.toByteData(format: ui.ImageByteFormat.png);
          if (byteData != null && mounted) {
            // Assigned directly rather than through setState: the bytes are
            // read by the sidebar, which rebuilds from the slide list anyway,
            // and a setState here would repaint the whole editor.
            _currentSlide!.thumbnailBytes = byteData.buffer.asUint8List();
            _slideStripRevision.value++;
          }
        } finally {
          // Without this the decoded frame lives until the next GC, which on a
          // 100-slide deck is most of a gigabyte of transient bitmaps.
          image.dispose();
        }
      });
    } on Object {
      // A capture failure costs a stale thumbnail, never the edit session.
    } finally {
      _capturingPreview = false;
    }
  }

  /// Resolution for slide thumbnails, from the quality tier.
  ///
  /// The stage is 1600px wide, so a 240px thumbnail is a ratio of 0.15. Reading
  /// it from settings means the low tier genuinely allocates less rather than
  /// just claiming to.
  double _thumbnailPixelRatio() {
    final maxEdge = _settings.snapshot.effectiveThumbnailMaxEdge;
    return (maxEdge / PresentationPage.stageWidth).clamp(0.05, 1.0);
  }

  /// Completes after the next frame is rasterized.
  Future<void> _nextFrame() {
    final completer = Completer<void>();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!completer.isCompleted) completer.complete();
    });
    return completer.future;
  }

  /// Starts an untitled deck from scratch (also used by File > New).
  /// Starts a clean untitled deck.
  ///
  /// [useInitialTemplate] is true only on first launch, so File > New and PDF
  /// import get a blank slide rather than re-seeding the launch template.
  void _startFreshPresentation({bool useInitialTemplate = false}) {
    // A template seeds the first deck when the home screen picked one; the
    // fallback is a single blank slide.
    final template = (useInitialTemplate && widget.initialTemplateId != null)
        ? DeckTemplate.byId(widget.initialTemplateId!)
        : null;

    setState(() {
      _presentation = template?.build() ??
          Presentation(
            id: 'presentation_${DateTime.now().millisecondsSinceEpoch}',
            title: 'Untitled presentation',
            slides: [
              Slide(id: UniqueKey().toString(), title: 'Slide 1', elements: []),
            ],
          );
      _currentSlide = _presentation!.slides.first;
      _selectedElementIds.clear();
      _isUntitledDeck = true;
    });
    _history.baseline(_presentation!);
    _savedModificationVersion = _modificationVersion;
    _syncWindowTitle();
  }

  void _deselectAllElements() {
    // Empty text boxes are kept alive: the user may have only cleared the
    // original placeholder and intends to type replacement content.
    FocusManager.instance.primaryFocus?.unfocus();
    _canvasFocusNode.requestFocus();
    setState(() {
      _selectedElementIds.clear();
    });
  }

  void _handleElementSelection(String elementId) {
    final isMultiSelect = HardwareKeyboard.instance.isShiftPressed ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;

    FocusManager.instance.primaryFocus?.unfocus();
    _canvasFocusNode.requestFocus();
    setState(() {
      if (isMultiSelect) {
        if (_selectedElementIds.contains(elementId)) {
          _selectedElementIds.remove(elementId);
        } else {
          _selectedElementIds.add(elementId);
        }
      } else {
        _selectedElementIds.clear();
        _selectedElementIds.add(elementId);
      }
    });
  }

  void _groupSelectedElements() {
    if (_currentSlide == null || _selectedElementIds.length < 2) return;
    final List<Element> selected = [];
    for (final id in _selectedElementIds) {
      final index = _currentSlide!.elements.indexWhere((e) => e.id == id);
      if (index != -1) {
        selected.add(_currentSlide!.elements[index]);
      }
    }

    if (selected.length >= 2) {
      final newGroupId = UniqueKey().toString();
      final group = GroupElement.fromElements(
        id: newGroupId,
        elements: selected,
      );

      _mutate(() {
        for (final el in selected) {
          _currentSlide!.removeElement(el.id);
        }
        _currentSlide!.addElement(group);
        _selectedElementIds.clear();
        _selectedElementIds.add(newGroupId);
      }, coalesceKey: 'group');
      _scheduleSlidePreviewCapture();
    }
  }

  void _ungroupSelectedElements() {
    if (_currentSlide == null || _selectedElementIds.isEmpty) return;
    final List<String> newSelected = [];
    _mutate(() {
      for (final id in _selectedElementIds.toList()) {
        final index = _currentSlide!.elements.indexWhere((e) => e.id == id);
        if (index != -1) {
          final element = _currentSlide!.elements[index];
          if (element is GroupElement) {
            _currentSlide!.removeElement(id);
            for (final child in element.elements) {
              _currentSlide!.addElement(child);
              newSelected.add(child.id);
            }
          }
        }
      }
      if (newSelected.isNotEmpty) {
        _selectedElementIds.clear();
        _selectedElementIds.addAll(newSelected);
      }
    }, coalesceKey: 'ungroup');
    _scheduleSlidePreviewCapture();
  }

  // ------------------------------------------------------------------ io

  /// Saves with the remembered format so plain Ctrl+S never interrupts with
  /// a dialog; untitled decks fall through to Save As first.
  Future<void> _savePresentation() async {
    if (_isUntitledDeck) {
      await _saveAsPresentation();
      return;
    }
    await _writeDeck(_lastDeckSaveMode);
  }

  Future<void> _saveAsPresentation() async {
    if (_presentation == null || !mounted) return;
    final suggestedName = (_presentation!.title.isEmpty
            ? 'presentation'
            : _presentation!.title)
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final location = await getSaveLocation(
      suggestedName: '$suggestedName.sldeck',
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Slide deck', extensions: ['sldeck']),
      ],
    );
    if (location == null) return;
    await _writeDeckTo(location.path, DeckSaveMode.full);
    setState(() => _isUntitledDeck = false);
  }

  /// Exports honor Save As for untitled decks instead of silently writing
  /// to the default Documents path.
  Future<void> _exportDeck(DeckSaveMode mode) async {
    if (_isUntitledDeck) {
      await _saveAsPresentation();
      return;
    }
    await _writeDeck(mode);
  }

  Future<void> _writeDeck(DeckSaveMode mode, {bool quiet = false}) async {
    await _writeDeckTo(_withSldeckExtension(_filePath), mode, quiet: quiet);
  }

  Future<void> _writeDeckTo(String targetPath, DeckSaveMode mode,
      {bool quiet = false}) async {
    if (_presentation == null || !mounted) return;
    try {
      await _deckCodec.writeBundle(
        _presentation!,
        targetPath,
        mode: mode,
        importedFonts: FontLibraryService.instance.importedFonts,
      );
      if (!mounted) return;
      _savedModificationVersion = _modificationVersion;
      RecentDecksStore.instance.record(targetPath, _presentation!.title);
      setState(() => _lastDeckSaveMode = mode);
      if (!quiet) {
        _toast(mode == DeckSaveMode.full
            ? 'Saved with media, fonts and previews'
            : 'Light document saved (elements only)');
      }
      _syncWindowTitle(path: targetPath);
    } on FileSystemException catch (error) {
      if (!mounted || quiet) return;
      _toast('Saving failed: ${error.message}');
    }
  }

  static String _defaultDeckPath() {
    final home =
        Platform.environment['HOME'] ?? Directory.systemTemp.path;
    return '$home/Documents/presentation.sldeck';
  }

  String _withSldeckExtension(String path) {
    final dotIndex = path.lastIndexOf('.');
    final stem = dotIndex <= 0 ? path : path.substring(0, dotIndex);
    return '$stem.sldeck';
  }

  /// Initial launch path: adopt the deck directly, or a legacy JSON file.
  ///
  /// Anything else (a .pptx, a PDF, an image, a renamed binary) is reported as
  /// a toast; it used to reach `readAsString` and crash on utf-8 decode.
  Future<void> _openFromDisk() async {
    final file = File(_filePath);
    final format = const DeckFormatDetector().detect(file);

    if (format == DeckFormat.sldeck || _filePath.endsWith('.sldeck')) {
      await _adoptLoadedDeck(_filePath);
      return;
    }

    if (format == DeckFormat.pdf) {
      await _importPdfFile(file);
      return;
    }

    if (format == DeckFormat.pptx) {
      await _openPptxFromLaunch(file);
      return;
    }

    final Presentation loaded;
    try {
      loaded = await _documentStorage.load(file);
    } on DocumentLoadException catch (error) {
      if (!mounted) return;
      _toast(error.message);
      return;
    }
    if (!mounted) return;

    RecentDecksStore.instance.record(_filePath, loaded.title);
    setState(() {
      _presentation = loaded;
      if (_presentation!.slides.isNotEmpty) {
        _currentSlide = _presentation!.slides.first;
      }
      _isUntitledDeck = false;
    });
    _history.baseline(loaded);
    _savedModificationVersion = _modificationVersion;
    _syncWindowTitle();
    _scheduleSlidePreviewCapture();
  }

  /// Opens a .pptx handed to the app on launch as a fresh deck.
  Future<void> _openPptxFromLaunch(File file) async {
    _startFreshPresentation();
    if (!mounted || _presentation == null) return;
    try {
      final result = await PptxImporter().importFile(file.path);
      if (!mounted || result.presentation.slides.isEmpty) return;
      setState(() {
        _presentation = result.presentation;
        _currentSlide = result.presentation.slides.first;
        _selectedElementIds.clear();
        _isUntitledDeck = true;
      });
      _history.baseline(_presentation!);
      _savedModificationVersion = _modificationVersion;
      _syncWindowTitle();
      _scheduleSlidePreviewCapture();
      final lost = result.droppedCount + result.degradedCount;
      _toast(
        'Imported ${result.presentation.slides.length} slide(s)'
        '${lost > 0 ? ' — $lost fidelity note(s)' : ''}',
      );
    } on PptxFormatException catch (error) {
      if (mounted) _toast('Import failed: ${error.message}');
    } on Object catch (error) {
      if (mounted) _toast('Import failed: $error');
    }
  }

  /// File > Open: native picker, then swap this window's document.
  /// Unsaved edits are resolved first — opening used to throw them away.
  Future<void> _showOpenDialog() async {
    if (!await _resolveUnsavedChanges()) return;
    const XTypeGroup deckGroup = XTypeGroup(
      label: 'Slide decks',
      extensions: ['sldeck'],
    );
    final XFile? file;
    try {
      file = await openFile(acceptedTypeGroups: [deckGroup]);
    } catch (_) {
      return;
    }
    if (file == null) return;
    await _adoptLoadedDeck(file.path);
  }

  /// Loads [path] into this editor window, resetting history and selection.
  Future<void> _adoptLoadedDeck(String path) async {
    try {
      final result = await _deckCodec.readBundle(path);
      if (!mounted) return;
      RecentDecksStore.instance.record(path, result.presentation.title);
      setState(() {
        _presentation = result.presentation;
        if (_presentation!.slides.isNotEmpty) {
          _currentSlide = _presentation!.slides.first;
        }
        _selectedElementIds.clear();
        _isUntitledDeck = false;
      });
      _history.baseline(_presentation!);
      _savedModificationVersion = _modificationVersion;
      _toast(result.saveMode == DeckSaveMode.full
          ? 'Deck loaded (${result.savedAt.toLocal()}), media restored.'
          : 'Light document loaded (${result.savedAt.toLocal()}).');
      _syncWindowTitle(path: path);
      _scheduleSlidePreviewCapture();
    } on DeckLoadException catch (error) {
      if (!mounted) return;
      // A failed read of the main file falls back to its .bak twin once.
      final backup = File('$path.bak');
      if (backup.existsSync()) {
        _toast('${error.message}; trying the backup copy...');
        await _adoptLoadedDeck(backup.path);
        return;
      }
      _toast('Could not open deck: ${error.message}');
    }
  }

  Future<void> _newPresentation() async {
    if (!await _resolveUnsavedChanges()) return;
    if (!mounted) return;
    _startFreshPresentation();
    _toast('New presentation created');
  }

  Future<void> _preventWindowCloseWhileDirty() async {
    try {
      await windowManager.ensureInitialized();
      await windowManager.setPreventClose(true);
    } catch (_) {}
  }

  Future<void> _syncWindowTitle({String? path}) async {
    try {
      await windowManager.setTitle(
        AppIdentity.windowTitle(
          documentTitle: _presentation?.title,
          fileName: path?.split(Platform.pathSeparator).last,
          isDirty: _hasUnsavedChanges,
        ),
      );
    } catch (_) {}
  }

  /// Asks what to do with unsaved edits. Returns true when it is safe to
  /// leave the editor / throw away content.
  Future<bool> _resolveUnsavedChanges() async {
    if (!_hasUnsavedChanges) return true;
    if (!mounted) return false;
    final choice = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Unsaved changes'),
        content: Text(
            '"${_presentation?.title ?? 'Presentation'}" has changes that are '
            'not saved yet.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('cancel'),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('discard'),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop('save'),
            child: Text(AppShortcuts.hint('save', 'Save')),
          ),
        ],
      ),
    );
    switch (choice) {
      case 'save':
        await _savePresentation();
        return !_hasUnsavedChanges;
      case 'discard':
        setState(() => _savedModificationVersion = _modificationVersion);
        return true;
      default:
        return false;
    }
  }

  @override
  Future<void> onWindowClose() async {
    final clean = await _resolveUnsavedChanges();
    if (!clean) return;
    await windowManager.setPreventClose(false);
    await windowManager.destroy();
  }

  // ------------------------------------------------------------- clipboard

  Future<void> _copySelectedElements() async {
    if (_currentSlide == null || _selectedElementIds.isEmpty) return;
    final picked = _currentSlide!.elements
        .where((e) => _selectedElementIds.contains(e.id))
        .toList();
    final anims = _currentSlide!.animations
        .where((a) => _selectedElementIds.contains(a.targetElementId))
        .toList();
    await DeckClipboard().putElements(picked, anims);
    _toast('Copied ${picked.length} element(s) - paste works across decks');
  }

  Future<void> _pasteElements() async {
    if (_currentSlide == null) return;
    final payload = await DeckClipboard().read();
    if (payload == null || !mounted) return;

    if (payload.isSlides) {
      final fresh = DeckClipboard.instantiateSlides(payload);
      _mutate(() {
        _presentation!.slides.addAll(fresh);
        _currentSlide = fresh.first;
        _selectedElementIds.clear();
      }, coalesceKey: 'paste-slides');
      _toast('Pasted ${fresh.length} slide(s)');
      _scheduleSlidePreviewCapture();
      return;
    }

    final (elements, anims, _) =
        DeckClipboard.instantiateElements(payload);
    _mutate(() {
      _currentSlide!.elements.addAll(elements);
      _currentSlide!.animations.addAll(anims);
      _selectedElementIds.clear();
      for (final e in elements) {
        _selectedElementIds.add(e.id);
      }
    }, coalesceKey: 'paste-elements');
    _scheduleSlidePreviewCapture();
  }

  // -------------------------------------------------------------- elements

  void _deleteSelectedElements() {
    if (_currentSlide == null || _selectedElementIds.isEmpty) return;
    final doomed = _selectedElementIds.toList();
    _mutate(() {
      for (final id in doomed) {
        _currentSlide!.removeElement(id);
        _currentSlide!.animations.removeWhere((a) => a.targetElementId == id);
      }
      _selectedElementIds.clear();
    }, coalesceKey: 'delete');
    _timeline.clearSelection();
    _scheduleSlidePreviewCapture();
  }

  // ------------------------------------------------- smart helpers (QoL)

  /// Offset reused by consecutive duplicates: duplicate an element, move it
  /// somewhere, and every following Ctrl+D repeats that same displacement —
  /// the fastest way to build grids and card rows.
  List<double>? _lastDupOffset;

  /// Starting boxes of freshly duplicated elements; when one of them is
  /// moved, its delta becomes [_lastDupOffset].
  final Map<String, List<double>> _dupBaselines = {};

  void _duplicateSelectedElements() {
    if (_currentSlide == null || _selectedElementIds.isEmpty) return;
    final offset = _lastDupOffset ?? const [20.0, 20.0];
    final List<String> newIds = [];
    _mutate(() {
      for (final id in _selectedElementIds.toList()) {
        final index = _currentSlide!.elements.indexWhere((e) => e.id == id);
        if (index != -1) {
          final element = _currentSlide!.elements[index];
          final newId = UniqueKey().toString();
          final dup = _duplicateWithOffset(element, newId, offset[0], offset[1]);
          _currentSlide!.addElement(dup);
          _dupBaselines[newId] = List<double>.from(dup.boundingBox);
          newIds.add(newId);
        }
      }
      _selectedElementIds.clear();
      _selectedElementIds.addAll(newIds);
    }, coalesceKey: 'duplicate');
    _scheduleSlidePreviewCapture();
  }

  // Snap guides: while an element is dragged its edges/center seek other
  // elements' edges/centers plus the slide's own lines.
  static const double _snapThreshold = 6;
  List<List<double>> _guideSegments = [];
  final List<SpacingSnap> _spacingHints = [];
  Timer? _guideClearTimer;

  List<double> _snapBox(Element moving, List<double> proposed) {
    final slide = _currentSlide;
    if (slide == null || proposed.length < 4) return proposed;
    const w = PresentationPage.stageWidth;
    const h = PresentationPage.stageHeight;

    final verticals = <double>[0, w / 2, w];
    final horizontals = <double>[0, h / 2, h];
    for (final other in slide.elements) {
      if (other.id == moving.id) continue;
      final b = other.boundingBox;
      if (b.length < 4) continue;
      verticals.addAll([b[0], b[0] + b[2] / 2, b[0] + b[2]]);
      horizontals.addAll([b[1], b[1] + b[3] / 2, b[1] + b[3]]);
    }

    ({double at, double dist})? bestV;
    for (final edge in [
      proposed[0],
      proposed[0] + proposed[2] / 2,
      proposed[0] + proposed[2]
    ]) {
      for (final target in verticals) {
        final d = (edge - target).abs();
        if (d <= _snapThreshold && (bestV == null || d < bestV.dist)) {
          bestV = (at: target, dist: d);
        }
      }
    }
    ({double at, double dist})? bestH;
    for (final edge in [
      proposed[1],
      proposed[1] + proposed[3] / 2,
      proposed[1] + proposed[3]
    ]) {
      for (final target in horizontals) {
        final d = (edge - target).abs();
        if (d <= _snapThreshold && (bestH == null || d < bestH.dist)) {
          bestH = (at: target, dist: d);
        }
      }
    }
    // When both axes compete, keep only the closer snap so the drag never
    // feels magnetized in two directions at once.
    if (bestV != null && bestH != null) {
      if (bestH.dist < bestV.dist) {
        bestV = null;
      } else {
        bestH = null;
      }
    }

    var x = proposed[0];
    var y = proposed[1];
    final segs = <List<double>>[];
    if (bestV != null) {
      final movingEdge = [
        proposed[0],
        proposed[0] + proposed[2] / 2,
        proposed[0] + proposed[2]
      ].reduce((a, b) =>
          (a - bestV!.at).abs() < (b - bestV.at).abs() ? a : b);
      x += bestV.at - movingEdge;
      segs.add([bestV.at, 0, bestV.at, h]);
    }
    if (bestH != null) {
      final movingEdge = [
        proposed[1],
        proposed[1] + proposed[3] / 2,
        proposed[1] + proposed[3]
      ].reduce((a, b) =>
          (a - bestH!.at).abs() < (b - bestH.at).abs() ? a : b);
      y += bestH.at - movingEdge;
      segs.add([0, bestH.at, w, bestH.at]);
    }

    // Equal-spacing detection on whichever axis has no competing edge snap.
    final others =
        slide.elements.where((e) => e.id != moving.id).toList();
    _spacingHints.clear();
    if (bestV == null) {
      final hSnap = computeHorizontalSpacing(proposed, others,
          threshold: _snapThreshold);
      if (hSnap != null) {
        x += hSnap.offset;
        _spacingHints.add(hSnap);
      }
    }
    if (bestH == null) {
      final vSnap = computeVerticalSpacing(proposed, others,
          threshold: _snapThreshold);
      if (vSnap != null) {
        y += vSnap.offset;
        _spacingHints.add(vSnap);
      }
    }

    if (segs.isEmpty && _spacingHints.isEmpty) {
      if (_guideSegments.isNotEmpty) {
        setState(() => _guideSegments = const []);
      }
      return [x, y, proposed[2], proposed[3]];
    }
    setState(() => _guideSegments = segs);
    _guideClearTimer?.cancel();
    _guideClearTimer = Timer(const Duration(milliseconds: 450), () {
      if (mounted) {
        setState(() {
          _guideSegments = const [];
          _spacingHints.clear();
        });
      }
    });
    return [x, y, proposed[2], proposed[3]];
  }

  void _nudgeSelected(double dx, double dy) {
    if (_currentSlide == null || _selectedElementIds.isEmpty) return;
    _mutate(() {
      for (final id in _selectedElementIds) {
        final index = _currentSlide!.elements.indexWhere((e) => e.id == id);
        if (index != -1) {
          final e = _currentSlide!.elements[index];
          final box = e.boundingBox;
          final updated = _copyBox(e, [box[0] + dx, box[1] + dy, box[2], box[3]]);
          _currentSlide!.updateElement(updated);
        }
      }
    }, coalesceKey: 'nudge');
    _scheduleSlidePreviewCapture();
  }

  Element _duplicateWithOffset(Element element, String newId, double dx, double dy) {
    final box = element.boundingBox;
    final newBox = [box[0] + dx, box[1] + dy, box[2], box[3]];
    if (element is TextElement) {
      return element.copyWith(boundingBox: newBox)._copyWithId(newId);
    } else if (element is MediaElement) {
      return element.copyWith(boundingBox: newBox)._copyWithId(newId);
    } else if (element is ImageElement) {
      return element.copyWith(boundingBox: newBox)._copyWithId(newId);
    } else if (element is ShapeElement) {
      return element.copyWith(boundingBox: newBox)._copyWithId(newId);
    } else if (element is GroupElement) {
      return element.copyWith(boundingBox: newBox)._copyWithId(newId);
    }
    return element;
  }

  Element _copyBox(Element element, List<double> box) {
    if (element is TextElement) return element.copyWith(boundingBox: box);
    if (element is MediaElement) return element.copyWith(boundingBox: box);
    if (element is ImageElement) return element.copyWith(boundingBox: box);
    if (element is ShapeElement) return element.copyWith(boundingBox: box);
    if (element is GroupElement) return element.copyWith(boundingBox: box);
    return element;
  }

  // ---------------------------------------------------------------- slides

  void _addNewSlide() {
    if (_presentation != null) {
      _mutate(() {
        final newSlide = Slide(
          id: UniqueKey().toString(),
          title: 'Slide ${_presentation!.slides.length + 1}',
          elements: [],
          backgroundColorHex:
              _currentSlide?.backgroundColorHex ?? '#FFFFFF',
        );
        _presentation!.slides.add(newSlide);
        _currentSlide = newSlide;
      }, coalesceKey: 'add-slide');
      _selectedElementIds.clear();
      _scheduleSlidePreviewCapture();
    }
  }

  void _duplicateSlide(int index) {
    if (_presentation == null) return;
    final Slide source = _presentation!.slides[index];
    // Element ids are preserved on purpose: morph matching pairs elements by
    // id across consecutive slides, so "duplicate then tweak" is what makes
    // a morph transition move content instead of crossfading it. Box lists
    // are cloned so in-place tweaks on either slide stay independent.
    final Slide copy = Slide(
      id: UniqueKey().toString(),
      title: source.title,
      elements: [
        for (final element in source.elements) _clonedForSlideCopy(element),
      ],
      backgroundColorHex: source.backgroundColorHex,
      animations: [
        for (final anim in source.animations)
          ElementAnimation(
            id: anim.id,
            targetElementId: anim.targetElementId,
            trigger: anim.trigger,
            delayMs: anim.delayMs,
            durationMs: anim.durationMs,
            tracks: [
              for (final t in anim.tracks)
                AnimationTrack(property: t.property, keyframes: [...t.keyframes]),
            ],
          ),
      ],
      morphTransition: source.morphTransition,
      morphDurationMs: source.morphDurationMs,
      morphLinks: Map<String, String>.from(source.morphLinks),
      // Seed the strip instantly; a fresh capture overwrites it shortly.
      thumbnailBytes: source.thumbnailBytes,
    );
    _mutate(() {
      final int insertAt = index + 1;
      if (insertAt >= _presentation!.slides.length) {
        _presentation!.slides.add(copy);
      } else {
        _presentation!.slides.insert(insertAt, copy);
      }
      _currentSlide = copy;
    }, coalesceKey: 'duplicate-slide');
    _selectedElementIds.clear();
    _scheduleSlidePreviewCapture();
  }

  /// Same-id twin of [element] for slide duplication; only the box list is
  /// cloned because every other field is replaced wholesale on edit.
  Element _clonedForSlideCopy(Element element) {
    final box = List<double>.from(element.boundingBox);
    if (element is TextElement) return element.copyWith(boundingBox: box);
    if (element is MediaElement) return element.copyWith(boundingBox: box);
    if (element is ImageElement) return element.copyWith(boundingBox: box);
    if (element is ShapeElement) return element.copyWith(boundingBox: box);
    if (element is PenElement) return element.copyWith(boundingBox: box);
    if (element is GroupElement) return element.copyWith(boundingBox: box);
    return element;
  }

  void _duplicateCurrentSlide() {
    final index =
        _currentSlide == null || _presentation == null
            ? -1
            : _presentation!.slides.indexOf(_currentSlide!);
    if (index >= 0) _duplicateSlide(index);
  }

  void _deleteSlide(int index) {
    if (_presentation == null) return;
    _mutate(() {
      final removed = _presentation!.slides[index];
      _presentation!.slides.removeAt(index);
      if (_currentSlide == removed && _presentation!.slides.isNotEmpty) {
        _currentSlide = _presentation!.slides.first;
      } else if (_presentation!.slides.isEmpty) {
        _currentSlide = null;
      }
    }, coalesceKey: 'delete-slide');
    _selectedElementIds.clear();
    _scheduleSlidePreviewCapture();
  }

  void _reorderSlide(int fromIndex, int toIndex) {
    if (_presentation == null) return;
    if (toIndex < 0 || toIndex >= _presentation!.slides.length) return;
    _mutate(() {
      final Slide moved = _presentation!.slides.removeAt(fromIndex);
      _presentation!.slides.insert(toIndex, moved);
    }, coalesceKey: 'reorder-slide');
    _scheduleSlidePreviewCapture();
  }

  void _reorderElements(int fromIndex, int toIndex) {
    final slide = _currentSlide;
    if (slide == null || fromIndex == toIndex) return;
    _mutate(() {
      final moved = slide.elements.removeAt(fromIndex);
      slide.elements.insert(toIndex, moved);
    }, coalesceKey: 'reorder-element');
    _scheduleSlidePreviewCapture();
  }

  void _renameElement(String id, String name) {
    final element = _currentSlide?.elements.firstWhere((e) => e.id == id);
    if (element == null) return;
    _mutate(
      () => _currentSlide?.updateElement(_withName(element, name)),
      coalesceKey: 'rename:$id',
    );
  }

  Element _withName(Element element, String name) {
    if (element is TextElement) return element.copyWith(name: name);
    if (element is MediaElement) return element.copyWith(name: name);
    if (element is ImageElement) return element.copyWith(name: name);
    if (element is ShapeElement) return element.copyWith(name: name);
    if (element is PenElement) return element.copyWith(name: name);
    if (element is GroupElement) return element.copyWith(name: name);
    return element;
  }

  void _duplicateElementById(String id) {
    final slide = _currentSlide;
    final element = slide?.elements.firstWhere((e) => e.id == id);
    if (slide == null || element == null) return;
    final copy = element.copyWithId('${id}_copy_${DateTime.now().millisecondsSinceEpoch}');
    copy.boundingBox[0] += 20;
    copy.boundingBox[1] += 20;
    _mutate(() => slide.addElement(copy), coalesceKey: 'duplicate-element');
  }

  void _deleteElementById(String id) {
    final slide = _currentSlide;
    if (slide == null) return;
    _mutate(() {
      slide.removeElement(id);
      slide.animations.removeWhere((a) => a.targetElementId == id);
    }, coalesceKey: 'delete-element:$id');
    _selectedElementIds.remove(id);
    _timeline.clearSelection();
  }

  String _selectedElementLabel() {
    final element = _singleSelection;
    if (element == null) return '';
    return element.name?.isNotEmpty == true
        ? element.name!
        : element.runtimeType.toString().replaceAll('Element', '').toLowerCase();
  }

  Element? get _singleSelection {
    if (_currentSlide == null || _selectedElementIds.length != 1) return null;
    for (final e in _currentSlide!.elements) {
      if (e.id == _selectedElementIds.first) return e;
    }
    return null;
  }

  // ------------------------------------------------------------- animations

  void _applyPresetForSelection(String presetId) {
    final slide = _currentSlide;
    final element = _singleSelection;
    if (slide == null || element == null) return;
    final preset =
        kAnimationPresets.where((p) => p.id == presetId).firstOrNull;
    if (preset == null) return;
    final anim = ElementAnimation(
      id: 'anim-${DateTime.now().microsecondsSinceEpoch}',
      targetElementId: element.id,
      trigger: AnimationTrigger.onSlideStart,
      durationMs: preset.durationMs,
      tracks: preset.build(element.boundingBox),
    );
    _mutate(() => slide.animations.add(anim),
        coalesceKey: 'add-animation:${element.id}:$presetId');
    _toast('${preset.label} added - press play to preview');
  }

  void _updateAnimation(
      String animId, ElementAnimation Function(ElementAnimation) change) {
    final slide = _currentSlide;
    if (slide == null) return;
    _mutate(() {
      for (var i = 0; i < slide.animations.length; i++) {
        if (slide.animations[i].id == animId) {
          slide.animations[i] = change(slide.animations[i]);
        }
      }
    }, coalesceKey: 'update-animation:$animId');
  }

  void _deleteAnimation(String animId) {
    final slide = _currentSlide;
    if (slide == null) return;
    _mutate(
        () => slide.animations.removeWhere((a) => a.id == animId),
        coalesceKey: null);
    _timeline.clearSelection();
  }

  List<Element> _nextSlideElements() {
    final pres = _presentation;
    final slide = _currentSlide;
    if (pres == null || slide == null) return const [];
    final i = pres.slides.indexOf(slide);
    if (i < 0 || i >= pres.slides.length - 1) return const [];
    return pres.slides[i + 1].elements;
  }

  void _setAnimationEasing(String animId, String easingId) {
    final slide = _currentSlide;
    if (slide == null) return;
    _mutate(() {
      for (var i = 0; i < slide.animations.length; i++) {
        if (slide.animations[i].id != animId) continue;
        final anim = slide.animations[i];
        slide.animations[i] = anim.copyWith(
          tracks: anim.tracks
              .map((t) => AnimationTrack(
                    property: t.property,
                    keyframes: [
                      if (t.keyframes.isNotEmpty) t.keyframes.first,
                      ...t.keyframes.skip(1).map((k) => k.copyWith(easingId: easingId)),
                    ],
                  ))
              .toList(),
        );
      }
    }, coalesceKey: 'anim-easing:$animId:$easingId');
  }

  void _openTimelineFor(String animId) {
    _timeline
      ..visible = true
      ..selectKeyframeless(animId);
    setState(() {});
  }

  void _addCustomCurve(CurveDef curve) {
    if (_presentation == null) return;
    _mutate(() => _presentation!.customCurves.add(curve),
        coalesceKey: 'add-curve:${curve.id}');
  }

  /// Replaces a deck curve in place.
  ///
  /// Keyframes reference curves by id, so editing one has to keep the id or
  /// every keyframe using it would silently fall back to linear.
  void _updateCustomCurve(CurveDef curve) {
    final deck = _presentation;
    if (deck == null) return;
    final index =
        deck.customCurves.indexWhere((existing) => existing.id == curve.id);
    if (index == -1) return;
    _mutate(() => deck.customCurves[index] = curve,
        coalesceKey: 'edit-curve:${curve.id}');
  }

  void _deleteCustomCurve(String curveId) {
    if (_presentation == null) return;
    _mutate(
        () => _presentation!.customCurves
            .removeWhere((c) => c.id == curveId),
        coalesceKey: 'delete-curve:$curveId');
  }

  // ------------------------------------------------------------ canvas ops

  void _onMarqueePanStart(DragStartDetails details) {
    if (_activeTool != CanvasTool.select || _currentSlide == null) return;
    setState(() {
      _marqueeStart = _globalToCanvas(details.globalPosition);
      _marqueeCurrent = _marqueeStart;
    });
  }

  void _onMarqueePanUpdate(DragUpdateDetails details) {
    if (_marqueeStart == null) return;
    setState(() {
      _marqueeCurrent = _globalToCanvas(details.globalPosition);
      _applyMarqueeSelection();
    });
  }

  /// Selects every element whose box lies at least half inside the band;
  /// rotated elements use their untransformed bounds for hit testing.
  void _applyMarqueeSelection() {
    final slide = _currentSlide;
    final start = _marqueeStart;
    final current = _marqueeCurrent;
    if (slide == null || start == null || current == null) return;
    final rect = Rect.fromPoints(start, current);
    for (final element in slide.elements) {
      final b = element.boundingBox;
      if (b.length < 4) continue;
      final box = Rect.fromLTRB(b[0], b[1], b[0] + b[2], b[1] + b[3]);
      final intersection = box.intersect(rect);
      final majority = !intersection.isEmpty &&
          intersection.width * intersection.height >=
              box.width * box.height * 0.5;
      if (majority) {
        _selectedElementIds.add(element.id);
      } else {
        _selectedElementIds.remove(element.id);
      }
    }
  }

  void _onMarqueePanEnd(DragEndDetails details) {
    setState(() {
      if (_marqueeStart != null && _marqueeCurrent != null) {
        _applyMarqueeSelection();
      }
      _marqueeStart = null;
      _marqueeCurrent = null;
    });
  }

  void _onCreationPanStart(DragStartDetails details) {
    if (!_activeTool.isCreationTool || _currentSlide == null) return;
    final start = _globalToCanvas(details.globalPosition);
    setState(() {
      _creationStart = start;
      _creationCurrent = start;
      _penPoints.clear();
    });
    if (_activeTool == CanvasTool.pen) return;

    // The element exists from the first frame of the drag and is resized
    // live below, so what you see while drawing IS the document.
    final element = _newElementForDrag(start, start);
    if (element == null) return;
    _creatingElementId = element.id;
    _mutate(() {
      _currentSlide!.elements.add(element);
      _selectedElementIds
        ..clear()
        ..add(element.id);
    }, coalesceKey: 'create-element:${element.id}');
  }

  /// Ink/fill color new elements start with so they never vanish against
  /// the slide background (black on white slides, white on dark ones).
  String _defaultInkColor() {
    final hex = _currentSlide?.backgroundColorHex ?? '#FFFFFF';
    return defaultInkColorFor(hex);
  }

  Element? _newElementForDrag(Offset start, Offset current) {
    switch (_activeTool) {
      case CanvasTool.text:
        return TextElement.plain(
          id: UniqueKey().toString(),
          text: '',
          fillColorHex: _defaultInkColor(),
          fontFamily:
              FontPreferencesService.instance.defaultFamily,
          boundingBox: [start.dx, start.dy, 1, 1],
        );
      case CanvasTool.image:
        return ImageElement(
          id: UniqueKey().toString(),
          boundingBox: [start.dx, start.dy, 1, 1],
        );
      case CanvasTool.rectangle:
      case CanvasTool.circle:
      case CanvasTool.triangle:
      case CanvasTool.star:
        final ink = _defaultInkColor();
        return ShapeElement(
          id: UniqueKey().toString(),
          shapeType: _activeTool.name,
          fillColorHex: ink,
          strokeColorHex: ink,
          strokeWidth: 2.0,
          boundingBox: [start.dx, start.dy, 1, 1],
        );
      case CanvasTool.line:
      case CanvasTool.arrow:
        final ink = _defaultInkColor();
        return ShapeElement(
          id: UniqueKey().toString(),
          shapeType: _activeTool.name,
          fillColorHex: ink,
          strokeColorHex: ink,
          strokeWidth: 2.0,
          boundingBox: [start.dx, start.dy, current.dx - start.dx, current.dy - start.dy],
        );
      case CanvasTool.select:
      case CanvasTool.pen:
        return null;
      // Chart and table insert themselves when chosen, never from a drag, so
      // there is nothing to create here.
      case CanvasTool.chart:
      case CanvasTool.table:
        return null;
    }
  }

  /// Minimum usable size per tool once the drag finishes.
  List<double> _finalBoxForDrag(Offset start, Offset current) {
    double w = (current.dx - start.dx).abs();
    double h = (current.dy - start.dy).abs();
    switch (_activeTool) {
      case CanvasTool.text:
        return [start.dx, start.dy, math.max(w, 60), math.max(h, 34)];
      case CanvasTool.image:
      case CanvasTool.rectangle:
      case CanvasTool.circle:
      case CanvasTool.triangle:
      case CanvasTool.star:
        return [
          math.min(start.dx, current.dx),
          math.min(start.dy, current.dy),
          math.max(w, 20),
          math.max(h, 20),
        ];
      default:
        return [start.dx, start.dy, current.dx - start.dx, current.dy - start.dy];
    }
  }

  void _onCreationPanUpdate(DragUpdateDetails details) {
    if (_creationStart == null) return;
    final local = _globalToCanvas(details.globalPosition);
    setState(() => _creationCurrent = local);
    if (_activeTool == CanvasTool.pen) {
      // Raw canvas-local samples; normalization happens once at commit time.
      _penPoints.addAll([local.dx, local.dy]);
      return;
    }
    final id = _creatingElementId;
    final slide = _currentSlide;
    if (id == null || slide == null) return;
    final angle = _dragAngle(_creationStart!, local);
    final box = _dragBox(_creationStart!, local, rotation: angle);
    final index = slide.elements.indexWhere((e) => e.id == id);
    if (index < 0) return;
    _mutate(() {
      slide.updateElement(slide.elements[index]
          .copyWithFields(boundingBox: box, rotation: angle));
    }, coalesceKey: 'create-element:$id');
  }

  /// Box spanning the drag so far. Closed shapes normalise to positive
  /// extents; open shapes become a minimal horizontal strip centered on the
  /// drag midpoint, with the angle carried by element rotation.
  List<double> _dragBox(Offset start, Offset current,
      {double rotation = 0}) {
    final bool isOpen =
        _activeTool == CanvasTool.line || _activeTool == CanvasTool.arrow;
    if (isOpen) {
      final length = math.max((current - start).distance, 1.0);
      final center = Offset((start.dx + current.dx) / 2,
          (start.dy + current.dy) / 2);
      return <double>[
        center.dx - length / 2,
        center.dy - 1,
        length,
        2,
      ];
    }
    return [
      math.min(start.dx, current.dx),
      math.min(start.dy, current.dy),
      math.max((current.dx - start.dx).abs(), 1),
      math.max((current.dy - start.dy).abs(), 1),
    ];
  }

  /// Drag angle in degrees for open shapes, measured from press to cursor.
  double _dragAngle(Offset start, Offset current) {
    if (_activeTool != CanvasTool.line && _activeTool != CanvasTool.arrow) {
      return 0;
    }
    return math.atan2(current.dy - start.dy, current.dx - start.dx) *
        180 /
        math.pi;
  }

  void _onCreationPanEnd(DragEndDetails details) {
    final start = _creationStart;
    final current = _creationCurrent;
    final id = _creatingElementId;
    final slide = _currentSlide;

    // Pen still commits its whole stroke on release.
    if (start != null && current != null && slide != null && id == null) {
      if (_activeTool == CanvasTool.pen) {
        final penElement = _buildPenElement();
        if (penElement != null) {
          _mutate(() {
            slide.elements.add(penElement);
            _selectedElementIds
              ..clear()
              ..add(penElement.id);
          }, coalesceKey: 'add-element');
        }
      }
    }

    if (start != null && current != null && slide != null && id != null) {
      final index = slide.elements.indexWhere((e) => e.id == id);
      if (index >= 0) {
        final isOpen =
            _activeTool == CanvasTool.line || _activeTool == CanvasTool.arrow;
        final Element updated = isOpen
            ? slide.elements[index].copyWithFields(
                boundingBox: _dragBox(start, current),
                rotation: _dragAngle(start, current),
              )
            : slide.elements[index].copyWithBox(_finalBoxForDrag(start, current));
        _mutate(() {
          slide.updateElement(updated);
        }, coalesceKey: 'create-element:$id');
      }
    }

    // Drawing tools hand control back to Select when the shape commits —
    // hold Shift while releasing to keep drawing more of the same. The pen
    // always stays armed for multi-stroke sketching.
    if (_activeTool != CanvasTool.pen &&
        !HardwareKeyboard.instance.isShiftPressed) {
      setState(() => _activeTool = CanvasTool.select);
    }
    setState(_resetCreationState);
    _scheduleSlidePreviewCapture();
  }

  PenElement? _buildPenElement() {
    if (_penPoints.length < 6) return null;
    double minX = double.infinity, minY = double.infinity;
    double maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (var i = 0; i + 1 < _penPoints.length; i += 2) {
      minX = math.min(minX, _penPoints[i]);
      maxX = math.max(maxX, _penPoints[i]);
      minY = math.min(minY, _penPoints[i + 1]);
      maxY = math.max(maxY, _penPoints[i + 1]);
    }
    final width = math.max(maxX - minX, 1.0);
    final height = math.max(maxY - minY, 1.0);
    final normalized = List<double>.generate(_penPoints.length, (i) {
      return i.isEven
          ? (_penPoints[i] - minX) / width
          : (_penPoints[i] - minY) / height;
    });
    return PenElement(
      id: UniqueKey().toString(),
      points: normalized,
      strokeWidth: 3.0,
      fillColorHex: _defaultInkColor(),
      boundingBox: [minX, minY, width, height],
    );
  }

  void _resetCreationState() {
    _creationStart = null;
    _creationCurrent = null;
    _creatingElementId = null;
    _penPoints.clear();
  }

  Offset _globalToCanvas(Offset global) {
    final RenderBox? box =
        _canvasRepaintKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return Offset.zero;
    return box.globalToLocal(global);
  }

  Widget? _buildMultiSelectionOverlay() {
    if (_currentSlide == null || _selectedElementIds.length < 2) return null;
    if (_previewTimeMs != null) return null;
    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity;

    for (final id in _selectedElementIds) {
      final index = _currentSlide!.elements.indexWhere((e) => e.id == id);
      if (index != -1) {
        final box = _currentSlide!.elements[index].boundingBox;
        if (box[0] < minX) minX = box[0];
        if (box[1] < minY) minY = box[1];
        if (box[0] + box[2] > maxX) maxX = box[0] + box[2];
        if (box[1] + box[3] > maxY) maxY = box[1] + box[3];
      }
    }

    if (minX == double.infinity) return null;
    final double groupW = maxX - minX;
    final double groupH = maxY - minY;

    return Positioned(
      left: minX,
      top: minY,
      width: groupW,
      height: groupH,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (details) {
          _dragStartGlobalPosition = details.globalPosition;
        },
        onPanUpdate: (details) {
          if (_dragStartGlobalPosition == null) return;
          final dx = details.globalPosition.dx - _dragStartGlobalPosition!.dx;
          final dy = details.globalPosition.dy - _dragStartGlobalPosition!.dy;
          _nudgeSelected(dx, dy);
          _dragStartGlobalPosition = details.globalPosition;
        },
        onPanEnd: (_) => _dragStartGlobalPosition = null,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: Ds.accent, width: 1.5),
            color: Ds.accent.withValues(alpha: 0.05),
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    return PopScope<bool>(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        final clean = await _resolveUnsavedChanges();
        if (clean && mounted) navigator.pop(true);
      },
      child: CallbackShortcuts(
        bindings: _shortcutBindings(),
        child: Focus(
          autofocus: true,
          focusNode: _canvasFocusNode,
          onKeyEvent: _handleCanvasKeyEvent,
          child: Scaffold(
            backgroundColor: Ds.bg,
            body: AnimatedBuilder(
              animation: _timeline,
              builder: (context, _) => Column(
                children: [
                  AppTitleBar(
                      title: 'Slide — ${_presentation?.title ?? 'Untitled'}'),
                  _topBar(),
                  Expanded(child: _workspaceRow()),
                  if (_timeline.visible)
                    TimelinePanel(
                      controller: _timeline,
                      labelFor: _elementLabelFor,
                      customCurves: _presentation?.customCurves ?? const [],
                      canvasSelectedElementId: _singleSelection?.id,
                      onSelectElement: (id) => _handleElementSelection(id),
                      onClose: () => setState(() {
                        _timeline.toggleVisible();
                        _ticker.stop();
                        _timeline.setPlaying(false);
                      }),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _elementLabelFor(String id) {
    final slide = _currentSlide;
    if (slide == null) return '(missing)';
    for (final e in slide.elements) {
      if (e.id == id) {
        if (e.name?.trim().isNotEmpty == true) return e.name!;
        final type = e.type.name;
        return type[0].toUpperCase() + type.substring(1);
      }
    }
    return '(missing)';
  }

  // ---------------------------------------------------------------- topbar

  Widget _topBar() {
    final fileName = _isUntitledDeck
        ? null
        : _filePath.split(Platform.pathSeparator).last;
    return Container(
      height: 44,
      decoration: const BoxDecoration(
        color: Ds.panel,
        border: Border(bottom: BorderSide(color: Ds.hairline)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 8),
          GhostIconButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Back to home',
            onTap: () async {
              if (!await _resolveUnsavedChanges()) return;
              if (!mounted) return;
              Navigator.of(context).pushReplacementNamed('/');
            },
          ),
          const SizedBox(width: 4),

          // File cluster.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _showFileMenu,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Ds.rSm),
                  border: Border.all(color: Ds.hairline),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: Ds.accent,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('File', style: Ds.valueDim),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Title + dirty marker + filename.
          _TitleChip(
            title: _presentation?.title ?? 'Presentation',
            dirty: _hasUnsavedChanges,
            fileName: fileName,
            onChanged: (t) {
              setState(() {
                if (t.trim().isEmpty) return;
                _presentation!.title = t.trim();
              });
              _syncWindowTitle();
            },
          ),

          const Spacer(),

          // Media insert lives here rather than in the tool dock: images from
          // disk, URLs, video and audio are one-shot inserts, not drag tools.
          FlatActionButton(
            label: 'Insert',
            icon: Icons.add_photo_alternate_outlined,
            expanded: false,
            onTap: _showImageMenu,
          ),

          const SizedBox(width: 8),
          const Hairline(vertical: true),
          const SizedBox(width: 6),

          // Tools live in the floating dock on the canvas; the top bar keeps
          // document-wide actions.
          GhostIconButton(
            icon: Icons.undo_rounded,
            tooltip: AppShortcuts.hint('undo', 'Undo'),
            onTap: _history.canUndo ? _undoLastChange : null,
          ),
          GhostIconButton(
            icon: Icons.redo_rounded,
            tooltip: AppShortcuts.hint('redo', 'Redo'),
            onTap: _history.canRedo ? _redoLastChange : null,
          ),
          GhostIconButton(
            icon: Icons.animation_rounded,
            tooltip: 'Toggle keyframe timeline',
            active: _timeline.visible,
            onTap: () => setState(() {
              _timeline.toggleVisible();
              if (!_timeline.visible) {
                _ticker.stop();
                _timeline.setPlaying(false);
              }
            }),
          ),

          const SizedBox(width: 6),
          const Hairline(vertical: true),
          const SizedBox(width: 10),

          PrimaryButton(
            label: 'Present',
            icon: Icons.play_arrow_rounded,
            onTap: _startPresentation,
            color: Ds.play,
          ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }

  Future<void> _showImageMenu() async {
    final RenderBox box = context.findRenderObject()! as RenderBox;
    final picked = await showDsMenu<String>(
      context: context,
      position: box.localToGlobal(const Offset(400, 40)),
      entries: const [
        MenuEntry('disk', 'Upload from disk',
            icon: Icons.folder_open_outlined),
        MenuEntry('url', 'Insert from URL', icon: Icons.link_rounded),
        MenuBreak(),
        MenuEntry('video', 'Insert video…', icon: Icons.videocam_outlined),
        MenuEntry('audio', 'Insert audio…', icon: Icons.audiotrack_rounded),
      ],
    );
    switch (picked) {
      case 'disk':
        _addImageFromDisk();
      case 'url':
        _addImageFromUrl();
      case 'video':
        _addMediaFromDisk(isVideo: true);
      case 'audio':
        _addMediaFromDisk(isVideo: false);
    }
  }

  static const List<String> _videoExtensions = [
    'mp4', 'webm', 'mkv', 'mov', 'avi',
  ];
  static const List<String> _audioExtensions = ['mp3', 'wav', 'ogg', 'flac', 'm4a'];

  Future<void> _addMediaFromDisk({required bool isVideo}) async {
    final exts = isVideo ? _videoExtensions : _audioExtensions;
    final XTypeGroup group = XTypeGroup(
      label: isVideo ? 'Video' : 'Audio',
      extensions: exts,
    );
    XFile? file;
    try {
      file = await openFile(acceptedTypeGroups: [group]);
    } catch (error) {
      if (!mounted) return;
      _toast('File dialog failed: $error');
      return;
    }
    if (file == null || !mounted || _currentSlide == null) return;
    final pickedPath = file.path;
    final newEl = isVideo
        ? VideoElement(id: UniqueKey().toString(), mediaUrl: pickedPath)
        : AudioElement(id: UniqueKey().toString(), mediaUrl: pickedPath);
    _mutate(() {
      _currentSlide!.elements.add(newEl);
      _selectedElementIds
        ..clear()
        ..add(newEl.id);
    }, coalesceKey: 'add-element');
    _scheduleSlidePreviewCapture();
  }

  Future<void> _showFileMenu() async {
    final RenderBox box = context.findRenderObject()! as RenderBox;
    final picked = await showDsMenu<String>(
      context: context,
      position: box.localToGlobal(const Offset(16, 42)),
      width: 230,
      entries: [
        MenuEntry('new', 'New presentation',
            icon: Icons.note_add_outlined),
        MenuEntry('open', 'Open…', icon: Icons.folder_open_outlined),
        MenuEntry('save', AppShortcuts.hint('save', 'Save'),
            icon: Icons.save_outlined),
        MenuEntry('saveAs', 'Save as…',
            icon: Icons.drive_file_rename_outline),
        MenuEntry('settings', 'Settings…', icon: Icons.settings_outlined),
        const MenuBreak(),
        MenuEntry('full', 'Export full deck (media+fonts)',
            icon: Icons.folder_zip_outlined),
        MenuEntry('light', 'Export light document',
            icon: Icons.description_outlined),
        MenuEntry('pdf', 'Export PDF…', icon: Icons.picture_as_pdf_outlined),
        MenuEntry('exportPptx', 'Export PowerPoint…',
            icon: Icons.slideshow_outlined),
        MenuBreak(),
        MenuEntry('importPdf', 'Import PDF…',
            icon: Icons.upload_file_outlined),
        MenuEntry('importPptx', 'Import PowerPoint…',
            icon: Icons.slideshow_outlined),
      ],
    );
    switch (picked) {
      case 'new':
        _newPresentation();
      case 'open':
        _showOpenDialog();
      case 'save':
        _savePresentation();
      case 'saveAs':
        _saveAsPresentation();
      case 'settings':
        if (mounted) Navigator.of(context).pushNamed('/settings');
      case 'full':
        _exportDeck(DeckSaveMode.full);
      case 'light':
        _exportDeck(DeckSaveMode.light);
      case 'pdf':
        _exportPdf();
      case 'exportPptx':
        _exportPptx();
      case 'importPdf':
        _importPdf();
      case 'importPptx':
        _importPptx();
    }
  }

  /// Imports a .pptx, appending its slides to the current deck.
  ///
  /// Runs the parse off the UI thread when background processing is enabled, so
  /// a large deck does not freeze the window; the extracted media lands in a
  /// temp directory the ImageElements point at.
  Future<void> _importPptx() async {
    const XTypeGroup pptxGroup = XTypeGroup(
      label: 'PowerPoint presentations',
      extensions: ['pptx'],
      mimeTypes: [
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      ],
    );
    XFile? file;
    try {
      file = await openFile(acceptedTypeGroups: [pptxGroup]);
    } catch (_) {
      return;
    }
    if (file == null) return;
    if (_presentation == null) _startFreshPresentation();
    if (!mounted || _presentation == null) return;

    final path = file.path;
    try {
      final result = await PptxImporter().importFile(path);
      if (!mounted) return;

      final imported = result.presentation.slides;
      if (imported.isEmpty) {
        _toast('Nothing could be imported from that presentation');
        return;
      }

      _mutate(
        () => _presentation!.slides.addAll(imported),
        coalesceKey: 'import-pptx',
      );
      // Adopt an imported theme and slide size when the deck was otherwise
      // empty, so the import is not squeezed into a mismatched stage.
      if (result.presentation.theme != null &&
          _presentation!.theme == null) {
        _presentation!.theme = result.presentation.theme;
        _presentation!.slideSize = result.presentation.slideSize;
      }
      setState(() {
        _currentSlide = imported.first;
        _selectedElementIds.clear();
      });

      final lost = result.droppedCount + result.degradedCount;
      _toast(
        'Imported ${imported.length} slide(s)'
        '${lost > 0 ? ' — $lost fidelity note(s)' : ''}',
      );
      _scheduleSlidePreviewCapture();
    } on PptxFormatException catch (error) {
      if (mounted) _toast('Import failed: ${error.message}');
    } on Object catch (error) {
      if (mounted) _toast('Import failed: $error');
    }
  }

  // ------------------------------------------------------------------- pdf

  Future<void> _exportPptx() async {
    if (_presentation == null || !mounted) return;
    final clean = _presentation!.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final location = await getSaveLocation(
      suggestedName: '$clean.pptx',
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'PowerPoint presentations',
          extensions: ['pptx'],
          mimeTypes: [
            'application/vnd.openxmlformats-officedocument.presentationml.presentation',
          ],
        ),
      ],
    );
    if (location == null || !mounted) return;

    final base = _presentation!;
    final exported = PptxExporter().exportBytes(base);
    try {
      File(location.path).writeAsBytesSync(exported.bytes);
      if (!mounted) return;
      final notes =
          exported.warnings.where((w) => w.severity == ImportSeverity.degraded)
              .length;
      _toast(
        notes == 0
            ? 'Exported ${base.slides.length} slides to PowerPoint'
            : 'Exported with $notes degraded element(s)',
      );
    } on Object {
      if (mounted) _toast('Export failed: could not write the file');
    }
  }

  Future<void> _exportPdf() async {
    if (_presentation == null || !mounted) return;
    if (_isUntitledDeck) {
      final location = await getSaveLocation(
        suggestedName:
            '${_presentation!.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}.pdf',
        acceptedTypeGroups: const [
          XTypeGroup(label: 'PDF', extensions: ['pdf'])
        ],
      );
      if (location == null || !mounted) return;
      await _renderSlidesToPdf(location.path);
      return;
    }
    final target = _withSldeckExtension(_filePath).replaceAll('.sldeck', '.pdf');
    await _renderSlidesToPdf(target);
  }

  /// Rasterizes every slide through the canvas boundary and assembles the
  /// PDF. The keyframe bar must close first: it gates thumbnail captures
  /// because the stage may show an animated pose.
  Future<void> _renderSlidesToPdf(String targetPath) async {
    if (_presentation == null || !mounted) return;
    final originalSlide = _currentSlide!;
    final timelineWasVisible = _timeline.visible;
    if (timelineWasVisible) _toggleTimeline();

    final pages = <Uint8List>[];
    try {
      for (final slide in _presentation!.slides) {
        setState(() {
          _currentSlide = slide;
          _selectedElementIds.clear();
        });
        // Let layout and async image decodes settle before the shot.
        await WidgetsBinding.instance.endOfFrame;
        await Future<void>.delayed(const Duration(milliseconds: 120));
        final boundary =
            _canvasRepaintKey.currentContext?.findRenderObject()
                as RenderRepaintBoundary?;
        if (boundary == null) continue;
        final image = await boundary.toImage(pixelRatio: 2);
        final data =
            await image.toByteData(format: ui.ImageByteFormat.png);
        if (data != null) {
          pages.add(data.buffer.asUint8List());
        }
        if (mounted) {
          _toast('Rendering ${pages.length}/${_presentation!.slides.length}…');
        }
      }
      await PdfService.writePdf(targetPath, pages);
      if (!mounted) return;
      _toast('PDF exported (${pages.length} pages)');
    } catch (error) {
      if (mounted) _toast('PDF export failed: $error');
    } finally {
      if (mounted) {
        setState(() => _currentSlide = originalSlide);
        if (timelineWasVisible) _toggleTimeline();
      }
    }
  }

  Future<void> _importPdf() async {
    const XTypeGroup pdfGroup = XTypeGroup(
      label: 'PDF documents',
      extensions: ['pdf'],
      mimeTypes: ['application/pdf'],
    );
    XFile? file;
    try {
      file = await openFile(acceptedTypeGroups: [pdfGroup]);
    } catch (_) {
      return;
    }
    if (file == null) return;
    await _importPdfFile(File(file.path));
  }

  /// Converts every page of [pdf] into slides, appending them to the deck.
  ///
  /// Split from [_importPdf] so the launch path can import a PDF handed to it
  /// on the command line without going through the picker.
  Future<void> _importPdfFile(File pdf) async {
    if (!mounted) return;
    if (_presentation == null) _startFreshPresentation();
    if (!mounted || _presentation == null) return;

    try {
      // Structured first: editable text/shapes/images with real geometry.
      final pages = await PdfSegmentationService.analyze(pdf.path);
      if (!mounted) return;
      final dir = Directory(
          '${Directory.systemTemp.path}${Platform.pathSeparator}'
          'slide_pdf_${DateTime.now().millisecondsSinceEpoch}');
      await dir.create(recursive: true);

      final newSlides = <Slide>[];
      var ocrPages = 0;
      for (var i = 0; i < pages.length; i++) {
        final seg = pages[i];
        if (seg.isEmpty) {
          // Nothing extractable (pure scan, exotic encoder) → raster page.
          final raster = await _rasterPdfPage(pdf.path, i);
          if (raster != null) newSlides.add(raster);
          continue;
        }
        newSlides.add(PdfSegmentationService.buildSlide(
          seg,
          pageIndex: i,
          imageWriter: (order, bytes) {
            final path =
                '${dir.path}${Platform.pathSeparator}img-$i-$order.jpg';
            File(path).writeAsBytesSync(bytes, flush: true);
            return path;
          },
        ));
        if (seg.usedOcr) ocrPages++;
      }

      if (newSlides.isEmpty) {
        _toast('Nothing could be extracted from that PDF');
        return;
      }
      _mutate(() => _presentation!.slides.addAll(newSlides),
          coalesceKey: 'import-pdf');
      setState(() {
        _currentSlide = newSlides.first;
        _selectedElementIds.clear();
      });
      _toast(
          'Imported ${newSlides.length} page(s)'
          '${ocrPages > 0 ? ', $ocrPages via OCR' : ''}');
      _scheduleSlidePreviewCapture();
    } on FileSystemException catch (error) {
      if (mounted) _toast('PDF import failed: ${error.message}');
    } on Object catch (error) {
      if (mounted) _toast('PDF import failed: $error');
    }
  }

  /// Raster fallback: one full-bleed image slide for a single page index,
  /// with any extractable page text parked in the notes.
  Future<Slide?> _rasterPdfPage(String pdfPath, int index) async {
    try {
      final doc = await pfx.PdfDocument.openFile(pdfPath);
      try {
        final page = doc.pages[index];
        final rendered = await page.render(fullWidth: 1600.toDouble(),
            fullHeight: 1600 * page.height / page.width);
        if (rendered == null) return null;
        final png = await PdfService.bgraToPng(rendered);
        final textPage = await page.loadText();
        final dir = Directory(
            '${Directory.systemTemp.path}${Platform.pathSeparator}'
            'slide_pdf_${DateTime.now().millisecondsSinceEpoch}');
        await dir.create(recursive: true);
        final imagePath =
            '${dir.path}${Platform.pathSeparator}page-${index + 1}.png';
        await File(imagePath).writeAsBytes(png, flush: true);
        return Slide(
          id: UniqueKey().toString(),
          title: 'Page ${index + 1}',
          notes: textPage?.fullText ?? '',
          elements: [
            ImageElement(
              id: UniqueKey().toString(),
              imageUrl: imagePath,
              imageSource: ImageSource.file,
              boundingBox: [0, 0, PresentationPage.stageWidth,
                  PresentationPage.stageHeight],
              name: 'PDF page ${index + 1}',
            ),
          ],
        );
      } finally {
        await doc.dispose();
      }
    } catch (_) {
      return null;
    }
  }

  // ------------------------------------------------------------- workspace

  Widget _workspaceRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ------------------------------------------------------ left panel
        Builder(builder: (context) {
          const double open = 236, closed = 46;
          final double w = _isLeftOpen ? open : closed;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            width: w,
            margin: const EdgeInsets.fromLTRB(10, 10, 0, 10),
            decoration: BoxDecoration(
              color: Ds.panel,
              borderRadius: BorderRadius.circular(Ds.rLg + 4),
              border: Border.all(color: Ds.hairline),
            ),
            // Content keeps its resting width while the container animates,
            // so rows never squeeze into an overflow mid-transition.
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Ds.rLg + 4),
              child: OverflowBox(
                minWidth: w,
                maxWidth: w,
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: w,
                  child: _isLeftOpen
                      ? LeftSidebar(data: _leftData(), onCollapse: _collapseLeft)
                      : LeftSidebarRail(
                          onExpand: () => setState(() => _isLeftOpen = true),
                          slideCount: _presentation?.slides.length ?? 0,
                          layerCount: _currentSlide?.elements.length ?? 0,
                        ),
                ),
              ),
            ),
          );
        }),

        // ---------------------------------------------------------- canvas
        Expanded(
          // Clipped at the region boundary. The stage is an infinite canvas, so
          // a panned or zoomed-out transform paints well outside this box; the
          // sidebar and inspector are siblings in the same Row, and without a
          // clip the canvas painted straight over them.
          //
          // The clip lives here rather than on the InteractiveViewer because the
          // viewer's own clipBehavior must stay Clip.none: it is what allows the
          // transform to exceed the child's bounds at all.
          child: ClipRect(
            child: Stack(
              children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _deselectAllElements,
                child: Container(
                  color: Colors.transparent,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: Listener(
                    key: _viewportKey,
                    onPointerDown: _maybeStartMiddleMousePan,
                    onPointerMove: _updateMiddleMousePan,
                    onPointerUp: (_) => _middleMousePanId = null,
                    onPointerCancel: (_) => _middleMousePanId = null,
                    child: InteractiveViewer(
                      transformationController: _zoomController,
                      minScale: ZoomHud.minScale,
                      maxScale: ZoomHud.maxScale,
                      panEnabled: false,
                      constrained: false,
                      alignment: Alignment.topLeft,
                      clipBehavior: Clip.none,
                      // The default (zero) margin forbids any transform
                      // that exposes canvas behind the slide, which stalled
                      // mouse-wheel zoom-out at cover-scale. An infinite
                      // margin makes this a true infinite canvas, so the
                      // full 25%-400% range from the HUD is reachable.
                      boundaryMargin: const EdgeInsets.all(double.infinity),
                      child: SizedBox(
                        // Same stage size the presentation page scales up;
                        // single source of truth so both modes agree.
                        width: PresentationPage.stageWidth,
                        height: PresentationPage.stageHeight,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Center(
                              child: AspectRatio(
                                aspectRatio: 16 / 9,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: parseHexColor(
                                        _currentSlide?.backgroundColorHex ??
                                            '#FFFFFF'),
                                    borderRadius: BorderRadius.circular(6),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x59000000),
                                        blurRadius: 18,
                                        offset: Offset(0, 8),
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: RepaintBoundary(
                                      key: _canvasRepaintKey,
                                      child: _canvasStack(),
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
                ),
              ),
              // Figma-style context toolbar for multi-selection alignment.
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: IgnorePointer(
                  ignoring: _selectedElementIds.length < 2,
                  child: AlignmentToolbar(
                    isVisible:
                        _selectedElementIds.length >= 2 && _previewTimeMs == null,
                    onAlign: _alignSelectedElements,
                  ),
                ),
              ),
              Positioned(
                right: 16,
                bottom: 16,
                child: ZoomHud(transformationController: _zoomController),
              ),
              // Floating tool dock on the canvas's left edge, vertically
              // centred so it is within short pointer reach from the stage.
              Positioned(
                left: 14,
                top: 0,
                bottom: 0,
                child: Center(
                  child: ToolDock(
                    activeTool: _activeTool,
                    onSelect: _selectCanvasTool,
                  ),
                ),
              ),
              // Diagnostics sit above every canvas layer but below the panels,
              // which are siblings outside this clip.
              const Positioned.fill(child: DiagnosticsHud()),
              ],
            ),
          ),
        ),

        // --------------------------------------------------- right inspector
        Builder(builder: (context) {
          const double open = 274, closed = 46;
          final double w = _isInspectorOpen ? open : closed;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            width: w,
            margin: const EdgeInsets.fromLTRB(0, 10, 10, 10),
            decoration: BoxDecoration(
              color: Ds.panel,
              borderRadius: BorderRadius.circular(Ds.rLg + 4),
              border: Border.all(color: Ds.hairline),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Ds.rLg + 4),
              child: OverflowBox(
                minWidth: w,
                maxWidth: w,
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: w,
                  child: _isInspectorOpen
                      ? _inspectorPanel()
                      : InspectorRail(
                          onExpand:
                              () => setState(() => _isInspectorOpen = true),
                          hasSelection: _selectedElementIds.isNotEmpty,
                        ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  SidebarData _leftData() {
    final slide = _currentSlide;
    return SidebarData(
      slides: _presentation?.slides ?? const [],
      currentSlide: slide,
      currentSlideIndex: slide == null
          ? 0
          : (_presentation?.slides.indexOf(slide) ?? 0),
      elements: slide?.elements ?? const [],
      selectedIds: _selectedElementIds.toList(),
      onSelectSlide: (index) {
        setState(() {
          _currentSlide = _presentation!.slides[index];
          _selectedElementIds.clear();
        });
        _scheduleSlidePreviewCapture();
      },
      onAddSlide: _addNewSlide,
      onDuplicateSlide: _duplicateSlide,
      onDeleteSlide: _deleteSlide,
      onMoveSlide: _reorderSlide,
      onSelectElement: _handleElementSelection,
      onRenameElement: _renameElement,
      onReorderElements: _reorderElements,
      onDuplicateElement: _duplicateElementById,
      onDeleteElement: _deleteElementById,
    );
  }

  void _collapseLeft() => setState(() => _isLeftOpen = false);

  Widget _inspectorPanel() {
    final element = _singleSelection;
    return InspectorPanel(
      slide: _currentSlide,
      selectedElement: element ?? TextElement.plain(id: '', text: ''),
      selectionCount: _selectedElementIds.length,
      selectedLabel: _selectedElementLabel(),
      customCurves: _presentation?.customCurves ?? const [],
      nextSlideElements: _nextSlideElements(),
      morphLinks: _currentSlide?.morphLinks ?? const {},
      // The Animate tab and the timeline are one workflow: opening the tab
      // opens the timeline, leaving it parks playback back to the resting scene.
      onSectionChanged: (section) {
        _timeline.setVisible(section == InspectorSection.animate);
      },
      actions: InspectorActions(
        onUpdate: (updated) {
          _mutate(
            () => _currentSlide?.updateElement(updated),
            coalesceKey: 'inspector:${updated.id}',
          );
          _scheduleSlidePreviewCapture();
        },
        onStartCanvasColorPick: (isStroke) {
          final String? targetId =
              _selectedElementIds.isNotEmpty ? _selectedElementIds.last : null;
          if (targetId != null) _startCanvasColorPick(targetId, isStroke);
        },
        onPickLocalImage: () {
          final String? targetId =
              _selectedElementIds.isNotEmpty ? _selectedElementIds.last : null;
          if (targetId != null) _pickLocalImage(targetId);
        },
        onDeleteSelected: _deleteSelectedElements,
        onBringToFront: () => _orderSelected(OrderOp.front),
        onBringForward: () => _orderSelected(OrderOp.forward),
        onSendBackward: () => _orderSelected(OrderOp.backward),
        onSendToBack: () => _orderSelected(OrderOp.back),
      ),
      animateCallbacks: AnimateCallbacks(
        onApplyPreset: _applyPresetForSelection,
        onTriggerChanged: (animId, trigger) => _updateAnimation(
            animId, (a) => a.copyWith(trigger: trigger)),
        onTimingChanged: (animId, delay, duration) => _updateAnimation(
            animId, (a) => a.copyWith(delayMs: delay, durationMs: duration)),
        onEasingChanged: _setAnimationEasing,
        onDeleteAnimation: _deleteAnimation,
        onOpenInTimeline: _openTimelineFor,
      ),
      onCollapse: () => setState(() => _isInspectorOpen = false),
      onSlideBackgroundChanged: (hex) {
        final presentation = _presentation;
        if (presentation == null) return;
        _mutate(() {
          for (final slide in presentation.slides) {
            slide.backgroundColorHex = hex;
          }
        }, coalesceKey: 'slide-bg');
        _scheduleSlidePreviewCapture();
      },
      onMorphTransitionChanged: (v) {
        final slide = _currentSlide;
        if (slide == null) return;
        _mutate(() => slide.morphTransition = v, coalesceKey: 'morph-toggle');
      },
      onMorphDurationChanged: (ms) {
        final slide = _currentSlide;
        if (slide == null) return;
        _mutate(() => slide.morphDurationMs = ms, coalesceKey: 'morph-dur');
      },
      onSetMorphLink: (fromId, toId) {
        final slide = _currentSlide;
        if (slide == null) return;
        _mutate(() {
          if (toId == null) {
            slide.morphLinks.remove(fromId);
          } else {
            slide.morphLinks[fromId] = toId;
          }
        }, coalesceKey: 'morph-link:$fromId');
      },
      onOpenCurveManager: () {
        if (_presentation == null) return;
        CurveManagerDialog.show(
          context,
          customCurves: _presentation!.customCurves,
          onCreate: _addCustomCurve,
          onDelete: _deleteCustomCurve,
          onUpdate: _updateCustomCurve,
          // Opening from the timeline seeds the editor with the selected
          // keyframe's curve and applies the choice back to it on Apply.
          initialSelectionId: _timeline.selectedKeyframeEasingId,
          onApply: _timeline.hasKeyframeSelection
              ? _timeline.applyEasingToSelection
              : null,
        );
      },
      onNotesChanged: (text) {
        if (_currentSlide == null) return;
        _mutate(() => _currentSlide!.notes = text,
            coalesceKey: 'notes:${_currentSlide!.id}');
      },
      onClearAnimations: () {
        final slide = _currentSlide;
        if (slide == null || slide.animations.isEmpty) return;
        _mutate(() => slide.animations.clear(), coalesceKey: null);
        _timeline.clearSelection();
      },
    );
  }

  void _orderSelected(OrderOp op) {
    final slide = _currentSlide;
    if (slide == null || _selectedElementIds.isEmpty) return;
    setState(() {
      for (final id in _selectedElementIds) {
        switch (op) {
          case OrderOp.front:
            slide.bringToFront(id);
          case OrderOp.forward:
            slide.bringForward(id);
          case OrderOp.backward:
            slide.sendBackward(id);
          case OrderOp.back:
            slide.sendToBack(id);
        }
      }
    });
  }

  // ----------------------------------------------------------- canvas stack

  Widget _canvasStack() {
    final multiOverlay = _buildMultiSelectionOverlay();
    final previewing = _previewTimeMs != null;
    final slide = _currentSlide;

    return Stack(
      children: [
        // Rubber-band selection bed: only reachable where no element sits.
        //
        // Live during preview too. Gating it on `previewing` meant that opening
        // the animation pane silently disabled marquee selection, so the pane
        // could not be used to inspect what it was animating.
        Positioned.fill(
          child: IgnorePointer(
            ignoring: _activeTool != CanvasTool.select,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: _onMarqueePanStart,
              onPanUpdate: _onMarqueePanUpdate,
              onPanEnd: _onMarqueePanEnd,
              child: const SizedBox.expand(),
            ),
          ),
        ),
        if (slide != null)
          ..._slideChildren(slide, previewing),
        if (multiOverlay != null)
          ValueListenableBuilder<bool>(
            valueListenable: _chromeVisibility,
            builder: (context, showChrome, child) =>
                showChrome ? child! : const SizedBox.shrink(),
            child: multiOverlay,
          ),
        if (_activeColorSampler != null && !previewing)
          Positioned.fill(
            child: EyedropperOverlay(
              sampler: _activeColorSampler!,
              onPick: _applyPickedColor,
              onCancel: _cancelColorPick,
            ),
          ),

        // Snap guide lines flash while a dragged element aligns with its
        // neighbours or the slide's own center/edges.
        for (final seg in _guideSegments)
          if (seg.length >= 4)
            Positioned(
              left: seg[0] - (seg[0] == seg[2] ? 0.5 : 0),
              top: seg[1] - (seg[1] == seg[3] ? 0.5 : 0),
              width: seg[0] == seg[2] ? 1 : seg[2],
              height: seg[1] == seg[3] ? 1 : seg[3],
              child: ColoredBox(color: Ds.accent.withValues(alpha: 0.8)),
            ),

        // Equal-spacing badges: red pills showing the shared gap between
        // flanking neighbours while a drag magnetizes to equal distances.
        for (final hint in _spacingHints)
          if (hint.hintRect.length >= 4 &&
              hint.hintRect[2] > 24 &&
              hint.hintRect[3] > 12)
            Positioned(
              left: hint.vertical
                  ? hint.hintRect[0]
                  : hint.hintRect[0] + hint.hintRect[2] / 2 - 26,
              top: hint.vertical
                  ? hint.hintRect[1] + hint.hintRect[3] / 2 - 9
                  : hint.hintRect[1],
              width: 52,
              height: 18,
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: Ds.accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${hint.gap.round()}',
                    style: TextStyle(
                        fontFamily: Ds.family,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: Colors.white),
                  ),
                ),
              ),
            ),

        // Rubber-band rectangle preview.
        if (_marqueeStart != null && _marqueeCurrent != null)
          Positioned(
            left: math.min(_marqueeStart!.dx, _marqueeCurrent!.dx),
            top: math.min(_marqueeStart!.dy, _marqueeCurrent!.dy),
            width: (_marqueeCurrent!.dx - _marqueeStart!.dx).abs(),
            height: (_marqueeCurrent!.dy - _marqueeStart!.dy).abs(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: Ds.accent, width: 1),
                color: Ds.accent.withValues(alpha: 0.06),
              ),
            ),
          ),
        // Creation layer: intercepts drags only while a drawing tool is
        // armed, so select mode stays clean.
        //
        // Live during preview: a drawing tool being armed is an explicit intent,
        // and refusing it while the animation pane is open meant the pane had to
        // be closed to add anything to the slide.
        Positioned.fill(
            child: IgnorePointer(
              ignoring: !_activeTool.isCreationTool,
              child: MouseRegion(
                cursor: _activeTool == CanvasTool.pen
                    ? SystemMouseCursors.precise
                    : SystemMouseCursors.precise,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: _onCreationPanStart,
                  onPanUpdate: _onCreationPanUpdate,
                  onPanEnd: _onCreationPanEnd,
                  child: _penPoints.isNotEmpty
                      ? SizedBox.expand(
                          child: CustomPaint(
                              painter:
                                  _PenPreviewPainter(points: _penPoints)))
                      : const SizedBox.expand(),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Slide elements, posed to the playhead when the animation pane is open.
  ///
  /// Both paths render the same [ElementWidget], so selection, resize grips and
  /// the rotation knob behave identically whether or not the pane is open. The
  /// preview path previously swapped in a gesture-free box, which is why the
  /// knobs vanished the moment the pane opened.
  List<Widget> _slideChildren(Slide slide, bool previewing) {
    if (!previewing) {
      return [
        for (final element in slide.elements)
          // Chrome visibility is watched per element rather than read from page
          // state, so suppressing it for a capture rebuilds only the selected
          // element's handles instead of the whole editor.
          ValueListenableBuilder<bool>(
            key: ValueKey(element.id),
            valueListenable: _chromeVisibility,
            builder: (context, showChrome, _) => ElementWidget(
              element: element,
              isSelected: _selectedElementIds.contains(element.id),
              showChrome: showChrome,
              onSelect: () => _handleElementSelection(element.id),
              onUpdate: (updated) {
                final snapped = _snapBox(element, updated.boundingBox);
                final corrected = snapped == updated.boundingBox
                    ? updated
                    : _copyBox(updated, snapped);
                _mutate(
                  () => _currentSlide?.updateElement(corrected),
                  coalesceKey: 'edit:${element.id}',
                );
                _scheduleSlidePreviewCapture();
              },
            ),
          ),
      ];
    }

    final timeline = SlideTimeline.build(slide.animations);
    // The deck's own curves have to reach the evaluator, or a keyframe using a
    // custom curve plays back as linear while looking right in the editor.
    final states = timeline.statesAt(
      _previewTimeMs!,
      extraCurves: _presentation?.customCurves ?? const [],
    );
    return [
      for (final element in slide.elements)
        _previewElement(element, states[element.id]),
    ];
  }

  /// Preview-mode element: positioned by its animated state at the playhead
  /// but still interactive — tapping selects, dragging moves the element's
  /// base pose so auto-keyframing writes the motion under the playhead.
  /// Renders [element] with its animated state applied.
  ///
  /// The animated pose is folded into a copy of the element rather than being
  /// layered on with wrapper widgets. Wrapping only handled position, rotation
  /// and opacity, so an animated fill colour or corner radius was evaluated and
  /// then thrown away — the renderer drew the resting value.
  ///
  /// Handing the posed element to the same [ElementWidget] the editor uses also
  /// means selection handles, resize grips and the rotation knob stay live while
  /// the animation pane is open, instead of the element becoming an inert box.
  Widget _previewElement(Element element, ElementAnimState? state) {
    final posed = state == null ? element : _applyAnimState(element, state);

    return ValueListenableBuilder<bool>(
      key: ValueKey('preview-${element.id}'),
      valueListenable: _chromeVisibility,
      builder: (context, showChrome, _) => ElementWidget(
        element: posed,
        isSelected: _selectedElementIds.contains(element.id),
        showChrome: showChrome,
        onSelect: () => _handleElementSelection(element.id),
        onUpdate: (updated) {
          // Edits during preview target the resting element, not the posed one:
          // writing the posed box would bake the animation into the document.
          final restingBox = List<double>.from(element.boundingBox);
          final posedBox = posed.boundingBox;
          final delta = [
            updated.boundingBox[0] - posedBox[0],
            updated.boundingBox[1] - posedBox[1],
            updated.boundingBox[2] - posedBox[2],
            updated.boundingBox[3] - posedBox[3],
          ];
          final nextBox = [
            restingBox[0] + delta[0],
            restingBox[1] + delta[1],
            restingBox[2] + delta[2],
            restingBox[3] + delta[3],
          ];

          final snapped = _snapBox(element, nextBox);
          final corrected = element.copyWithFields(
            boundingBox: snapped,
            rotation: updated.rotation - posed.rotation + element.rotation,
            cornerRadius:
                updated.cornerRadius - posed.cornerRadius + element.cornerRadius,
            anchorX: updated.anchorX,
            anchorY: updated.anchorY,
          );

          _mutate(
            () => _currentSlide?.updateElement(corrected),
            coalesceKey: 'edit:${element.id}',
          );
          // Auto-keyframe picks the change up from the mutation, so a drag while
          // the pane is open writes keyframes rather than silently moving the
          // resting pose.
          _scheduleSlidePreviewCapture();
        },
      ),
    );
  }

  /// Folds an [ElementAnimState] into a copy of [element].
  Element _applyAnimState(Element element, ElementAnimState state) {
    final box = element.boundingBox;
    return element.copyWithFields(
      boundingBox: state.affectsGeometry
          ? [
              state.x ?? box[0],
              state.y ?? box[1],
              state.width ?? box[2],
              state.height ?? box[3],
            ]
          : null,
      rotation: state.rotation,
      opacity: state.opacity,
      cornerRadius: state.cornerRadius,
      fillColorHex: state.fillColorHex,
    );
  }
}

extension _ElementCopyExtension on Element {
  Element _copyWithId(String newId) => copyWithId(newId);
}

enum OrderOp { front, forward, backward, back }

/// Click-to-rename chip showing deck title, dirty dot and file name.
class _TitleChip extends StatefulWidget {
  final String title;
  final bool dirty;
  final String? fileName;
  final ValueChanged<String> onChanged;

  const _TitleChip({
    required this.title,
    required this.dirty,
    required this.fileName,
    required this.onChanged,
  });

  @override
  State<_TitleChip> createState() => _TitleChipState();
}

class _TitleChipState extends State<_TitleChip> {
  bool _editing = false;
  late final TextEditingController _c = TextEditingController();
  late final FocusNode _f = FocusNode();

  @override
  void dispose() {
    _c.dispose();
    _f.dispose();
    super.dispose();
  }

  void _beginEdit() {
    setState(() => _editing = true);
    _c.text = widget.title;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _f.requestFocus();
      _c.selection =
          TextSelection(baseOffset: 0, extentOffset: _c.text.length);
    });
  }

  void _commit() {
    setState(() => _editing = false);
    widget.onChanged(_c.text);
  }

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      return SizedBox(
        width: 200,
        child: LineInput(
          controller: _c,
          autofocus: true,
          initial: widget.title,
          onSubmit: (_) => _commit(),
        ),
      );
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: _beginEdit,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.dirty)
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: const BoxDecoration(
                    color: Ds.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              Flexible(
                child: Text(
                  widget.title,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontFamily: Ds.family,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Ds.textPrimary),
                ),
              ),
              if (widget.fileName != null) ...[
                const SizedBox(width: 8),
                Text(widget.fileName!,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontFamily: Ds.family,
                        fontSize: 11,
                        color: Ds.textTertiary)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PenPreviewPainter extends CustomPainter {
  final List<double> points;

  const _PenPreviewPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 4) return;
    final path = Path();
    for (var i = 0; i + 1 < points.length; i += 2) {
      if (i == 0) {
        path.moveTo(points[0], points[1]);
      } else {
        path.lineTo(points[i], points[i + 1]);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Ds.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _PenPreviewPainter oldDelegate) =>
      oldDelegate.points.length != points.length;
}
