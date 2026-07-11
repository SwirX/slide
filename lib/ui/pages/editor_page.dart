import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:slide/core/config/app_shortcuts.dart';
import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:file_selector/file_selector.dart';
import 'package:slide/core/services/canvas_color_sampler.dart';
import 'package:slide/core/services/deck_bundle_codec.dart';
import 'package:slide/core/services/document_storage.dart';
import 'package:slide/core/services/font_library_service.dart';
import 'package:slide/core/services/font_preferences_service.dart';
import 'package:slide/core/services/recent_decks_store.dart';
import 'package:window_manager/window_manager.dart';
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/deck_manifest.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/element_copy.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/pen_element.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/components/dashed_rect.dart';
import 'package:slide/ui/components/element_widget.dart';
import 'package:slide/ui/components/alignment_toolbar.dart';
import 'package:slide/ui/painters/shape_painter.dart';
import 'package:slide/ui/components/slide_preview_card.dart';
import 'package:slide/ui/components/element_animations_panel.dart';
import 'package:slide/ui/components/curve_manager_dialog.dart';
import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/ui/components/element_layers_panel.dart';
import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/keyframe.dart';
import 'package:slide/ui/components/eyedropper_overlay.dart';
import 'package:slide/ui/components/zoom_hud.dart';
import 'package:slide/ui/components/property_inspector.dart';
import 'package:slide/ui/controllers/editor_history.dart';
import 'package:slide/ui/controllers/element_alignment.dart';
import 'package:slide/ui/controllers/canvas_tool.dart';
import 'package:slide/ui/pages/presentation_page.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({super.key, this.initialPath});

  /// Deck to open on launch; null starts a fresh untitled presentation.
  final String? initialPath;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> with WindowListener {
  final DocumentStorage _documentStorage = DocumentStorage();
  final DeckBundleCodec _deckCodec = DeckBundleCodec();
  late final String _filePath =
      widget.initialPath ?? _defaultDeckPath();
  final GlobalKey _canvasRepaintKey = GlobalKey();
  Timer? _previewDebounceTimer;
  bool _capturingPreview = false;
  DeckSaveMode _lastDeckSaveMode = DeckSaveMode.full;
  String? _lastSavedState;

  /// True once the document differs from the last saved copy.
  bool get _hasUnsavedChanges {
    if (_presentation == null || _lastSavedState == null) return false;
    return jsonEncode(_presentation!.toJson()) != _lastSavedState;
  }
  Presentation? _presentation;
  Slide? _currentSlide;
  final Set<String> _selectedElementIds = {};
  final List<Element> _clipboardElements = [];
  Offset? _dragStartGlobalPosition;
  Offset? _marqueeStart;
  Offset? _marqueeCurrent;
  bool _isSlidesOpen = true;
  bool _isEditingTitle = false;
  bool _isPropertiesOpen = true;
  final FocusNode _canvasFocusNode = FocusNode();
  final TransformationController _zoomController = TransformationController();
  int? _middleMousePanId;
  Offset? _middleMousePanLast;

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
    windowManager.addListener(this);
    _preventWindowCloseWhileDirty();
    // Decks open on demand from the home screen; launching the editor alone
    // always starts a clean, untitled presentation.
    if (widget.initialPath != null) {
      _openFromDisk();
    } else {
      _loadPresentation();
    }
  }

  @override
  void dispose() {
    _previewDebounceTimer?.cancel();
    _canvasFocusNode.dispose();
    _zoomController.dispose();
    super.dispose();
  }

  void _mutate(VoidCallback mutation, {String? coalesceKey}) {
    setState(mutation);
    if (_presentation != null) {
      _history.capture(_presentation!, coalesceKey: coalesceKey);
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

  // Bubbling handler: runs for keys no descendant consumed. When a text
  // field anywhere (canvas or inspector) owns the primary focus, deletion
  // shortcuts must stay inert so Backspace edits text instead of destroying
  // the element being edited.

  Map<ShortcutActivator, VoidCallback> _shortcutBindings() {
    VoidCallback guard(VoidCallback action) => () {
          if (_isTextInputActive()) return;
          action();
        };
    return {
      // Bare letters switch tools instantly; typing anywhere wins first.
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

  String _toolHint(String label, String action) {
    final k = AppShortcuts.key(action);
    return '$label (${k.keyLabel.toUpperCase()})';
  }

  void _switchToolByName(String toolName) {
    final match = CanvasTool.values.where((t) => t.name == toolName);
    if (match.isEmpty) return;
    setState(() {
      _activeTool = match.first;
      if (!_activeTool.isCreationTool) _resetCreationState();
    });
  }

  KeyEventResult _handleCanvasKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_isTextInputActive()) return KeyEventResult.ignored;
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
    if (event.logicalKey == LogicalKeyboardKey.space &&
        !_isTextInputActive()) {
      _goToNextSlide();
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('File dialog failed: $error'),
      ));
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('File dialog failed: $error'),
      ));
      return;
    }
    if (file == null || !mounted || _currentSlide == null) return;
    final pickedPath = file.path;
    final newEl = ImageElement(
      id: UniqueKey().toString(),
      imageUrl: pickedPath,
      imageSource: ImageSource.file,
    );
    _mutate(() {
      _currentSlide!.elements.add(newEl);
      _selectedElementIds
        ..clear()
        ..add(newEl.id);
    }, coalesceKey: 'add-element');
    _scheduleSlidePreviewCapture();
  }

  Future<void> _addImageFromUrl() async {
    final String? url = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final controller = TextEditingController(text: 'https://');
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
    final newEl = ImageElement(
      id: UniqueKey().toString(),
      imageUrl: url.trim(),
      imageSource: ImageSource.network,
    );
    _mutate(() {
      _currentSlide!.elements.add(newEl);
      _selectedElementIds.clear();
      _selectedElementIds.add(newEl.id);
    }, coalesceKey: 'add-element');
    _scheduleSlidePreviewCapture();
  }

  void _scheduleSlidePreviewCapture() {
    _previewDebounceTimer?.cancel();
    _previewDebounceTimer = Timer(const Duration(seconds: 2), () async {
      await _captureSlidePreview();
    });
  }

  /// Snapshots the canvas for the slide strip. Selection chrome would leak
  /// into thumbnails, so overlays are hidden for one frame around the shot
  /// and restored afterwards.
  Future<void> _captureSlidePreview() async {
    if (_currentSlide == null || _capturingPreview) return;
    _capturingPreview = true;
    final savedSelection = List<String>.from(_selectedElementIds);
    final hadSelection = savedSelection.isNotEmpty;
    try {
      if (hadSelection) {
        setState(() => _selectedElementIds.clear());
        await Future<void>.delayed(const Duration(milliseconds: 220));
      }
      final RenderRepaintBoundary? boundary = _canvasRepaintKey.currentContext
          ?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary != null && mounted) {
        final ui.Image image = await boundary.toImage(pixelRatio: 0.25);
        final ByteData? byteData =
            await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData != null && mounted) {
          setState(() {
            _currentSlide!.thumbnailBytes = byteData.buffer.asUint8List();
          });
        }
      }
    } catch (_) {
    } finally {
      _capturingPreview = false;
      if (hadSelection && mounted) {
        setState(() => _selectedElementIds.addAll(savedSelection));
      }
    }
  }

  void _loadPresentation() {
    final File file = File(_filePath);
    if (file.existsSync()) {
      if (_filePath.endsWith('.sldeck')) {
        _openDeckFile(_filePath);
        return;
      }
      _documentStorage.load(file).then((loadedPresentation) {
        setState(() {
          _presentation = loadedPresentation;
          if (_presentation != null && _presentation!.slides.isNotEmpty) {
            _currentSlide = _presentation!.slides.first;
          }
        });
        _history.baseline(_presentation!);
        _lastSavedState = jsonEncode(_presentation!.toJson());
        _scheduleSlidePreviewCapture();
      });
    } else {
      setState(() {
        _presentation = Presentation(
          id: 'presentation_1',
          title: 'New Presentation',
          slides: [
            Slide(id: UniqueKey().toString(), title: 'Slide 1', elements: []),
          ],
        );
        _currentSlide = _presentation!.slides.first;
      });
      _history.baseline(_presentation!);
    }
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Elements grouped (Ctrl+G)')),
      );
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

  /// Saves with the remembered format (full deck by default) so plain Ctrl+S
  /// never interrupts with a dialog.
  void _savePresentation() async {
    await _writeDeck(_lastDeckSaveMode);
  }

  Future<void> _writeDeck(DeckSaveMode mode) async {
    if (_presentation == null || !mounted) return;
    final String targetPath = _withSldeckExtension(_filePath);
    try {
      await _deckCodec.writeBundle(
        _presentation!,
        targetPath,
        mode: mode,
        importedFonts: FontLibraryService.instance.importedFonts,
      );
      if (!mounted) return;
      _lastSavedState = jsonEncode(_presentation!.toJson());
      RecentDecksStore.instance
          .record(targetPath, _presentation!.title);
      setState(() => _lastDeckSaveMode = mode);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          mode == DeckSaveMode.full
              ? 'Full deck saved with media, fonts and previews!'
              : 'Light document saved (elements only)!',
        ),
      ));
    } on FileSystemException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Saving failed: ${error.message}'),
      ));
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

  Future<void> _openDeckFile(String path, {bool isRetry = false}) async {
    try {
      final result = await _deckCodec.readBundle(path);
      if (!mounted) return;
      RecentDecksStore.instance
          .record(path, result.presentation.title);
      setState(() {
        _presentation = result.presentation;
        if (_presentation!.slides.isNotEmpty) {
          _currentSlide = _presentation!.slides.first;
        }
        _selectedElementIds.clear();
      });
      _history.baseline(_presentation!);
      _lastSavedState = jsonEncode(_presentation!.toJson());
      _scheduleSlidePreviewCapture();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          result.saveMode == DeckSaveMode.full
              ? 'Deck loaded (${result.savedAt.toLocal()}), media restored.'
              : 'Light document loaded (${result.savedAt.toLocal()}).',
        ),
      ));
    } on DeckLoadException catch (error) {
      if (!mounted) return;
      // A failed read of the main file falls back to its .bak twin once.
      final backup = File('$path.bak');
      if (!isRetry && backup.existsSync()) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${error.message}; trying the backup copy...'),
        ));
        await _openDeckFile(backup.path, isRetry: true);
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Could not open deck: ${error.message}'),
      ));
    }
  }

  void _deleteSelectedElements() {
    if (_currentSlide == null || _selectedElementIds.isEmpty) return;
    _mutate(() {
      for (final id in _selectedElementIds.toList()) {
        _currentSlide!.removeElement(id);
      }
      _selectedElementIds.clear();
    }, coalesceKey: 'delete');
    _scheduleSlidePreviewCapture();
  }

  void _duplicateSelectedElements() {
    if (_currentSlide == null || _selectedElementIds.isEmpty) return;
    final List<String> newIds = [];
    _mutate(() {
      for (final id in _selectedElementIds.toList()) {
        final index = _currentSlide!.elements.indexWhere((e) => e.id == id);
        if (index != -1) {
          final element = _currentSlide!.elements[index];
          final newId = UniqueKey().toString();
          final dup = _duplicateWithOffset(element, newId, 20.0, 20.0);
          _currentSlide!.addElement(dup);
          newIds.add(newId);
        }
      }
      _selectedElementIds.clear();
      _selectedElementIds.addAll(newIds);
    }, coalesceKey: 'duplicate');
    _scheduleSlidePreviewCapture();
  }

  void _copySelectedElements() {
    if (_currentSlide == null || _selectedElementIds.isEmpty) return;
    _clipboardElements.clear();
    for (final id in _selectedElementIds) {
      final index = _currentSlide!.elements.indexWhere((e) => e.id == id);
      if (index != -1) {
        _clipboardElements.add(_currentSlide!.elements[index]);
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied ${_clipboardElements.length} element(s)')),
    );
  }

  void _pasteElements() {
    if (_currentSlide == null || _clipboardElements.isEmpty) return;
    final List<String> newIds = [];
    _mutate(() {
      for (final element in _clipboardElements) {
        final newId = UniqueKey().toString();
        final pasted = _duplicateWithOffset(element, newId, 20.0, 20.0);
        _currentSlide!.addElement(pasted);
        newIds.add(newId);
      }
      _selectedElementIds.clear();
      _selectedElementIds.addAll(newIds);
    }, coalesceKey: 'paste');
    _scheduleSlidePreviewCapture();
  }

  void _nudgeSelected(double dx, double dy) {
    if (_currentSlide == null || _selectedElementIds.isEmpty) return;
    _mutate(() {
      for (final id in _selectedElementIds) {
        final index = _currentSlide!.elements.indexWhere((e) => e.id == id);
        if (index != -1) {
          final e = _currentSlide!.elements[index];
          final box = _getBoundingBox(e);
          final updated = _copyBox(e, [box[0] + dx, box[1] + dy, box[2], box[3]]);
          _currentSlide!.updateElement(updated);
        }
      }
    }, coalesceKey: 'nudge');
    _scheduleSlidePreviewCapture();
  }

  Element _duplicateWithOffset(Element element, String newId, double dx, double dy) {
    final box = _getBoundingBox(element);
    final newBox = [box[0] + dx, box[1] + dy, box[2], box[3]];
    if (element is TextElement) {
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

  List<double> _getBoundingBox(Element element) {
    return element.boundingBox;
  }

  Element _copyBox(Element element, List<double> box) {
    if (element is TextElement) return element.copyWith(boundingBox: box);
    if (element is ImageElement) return element.copyWith(boundingBox: box);
    if (element is ShapeElement) return element.copyWith(boundingBox: box);
    if (element is GroupElement) return element.copyWith(boundingBox: box);
    return element;
  }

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
      _scheduleSlidePreviewCapture();
    }
  }

  void _duplicateSlide(int index) {
    if (_presentation == null) return;
    final Slide source = _presentation!.slides[index];
    final Slide copy = Slide(
      id: UniqueKey().toString(),
      title: '${source.title} (copy)',
      elements: source.elements
          .map((element) => element.copyWithId(UniqueKey().toString()))
          .toList(),
      backgroundColorHex: source.backgroundColorHex,
      morphTransition: source.morphTransition,
      morphDurationMs: source.morphDurationMs,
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

  Element _withName(Element element, String name) {
    if (element is TextElement) return element.copyWith(name: name);
    if (element is ImageElement) return element.copyWith(name: name);
    if (element is ShapeElement) return element.copyWith(name: name);
    if (element is PenElement) return element.copyWith(name: name);
    if (element is GroupElement) return element.copyWith(name: name);
    return element;
  }

  void _renameElement(String id, String name) {
    final element = _currentSlide?.elements.firstWhere((e) => e.id == id);
    if (element == null) return;
    _mutate(
      () => _currentSlide?.updateElement(_withName(element, name)),
      coalesceKey: 'rename:$id',
    );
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
    _mutate(() => slide.removeElement(id), coalesceKey: 'delete-element:$id');
    _selectedElementIds.remove(id);
  }

  String _selectedElementLabel() {
    final slide = _currentSlide;
    if (slide == null || _selectedElementIds.length != 1) return '';
    for (final e in slide.elements) {
      if (e.id == _selectedElementIds.first) {
        return e.runtimeType.toString().replaceAll('Element', '').toLowerCase();
      }
    }
    return '';
  }

  void _addAnimationForSelection(AnimationTrigger trigger) {
    final slide = _currentSlide;
    if (slide == null || _selectedElementIds.length != 1) return;
    final elementId = _selectedElementIds.first;
    Element? target;
    for (final e in slide.elements) {
      if (e.id == elementId) target = e;
    }
    if (target == null) return;
    final box = target.boundingBox;
    const dur = 500.0;
    final anim = ElementAnimation(
      id: 'anim-${DateTime.now().microsecondsSinceEpoch}',
      targetElementId: elementId,
      trigger: trigger,
      durationMs: dur.toInt(),
      tracks: [
        AnimationTrack(property: 'opacity', keyframes: [
          Keyframe(timeMs: 0, value: 0, easingId: 'easeOut'),
          Keyframe(
              timeMs: dur, value: 1, easingId: 'easeOut'),
        ]),
        AnimationTrack(property: 'y', keyframes: [
          Keyframe(
              timeMs: 0, value: box[1] - 40, easingId: 'easeOut'),
          Keyframe(timeMs: dur, value: box[1], easingId: 'easeOut'),
        ]),
      ],
    );
    _mutate(() => slide.animations.add(anim),
        coalesceKey: 'add-animation:$elementId');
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
        coalesceKey: 'delete-animation:$animId');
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

  void _addCustomCurve(CurveDef curve) {
    if (_presentation == null) return;
    _mutate(() => _presentation!.customCurves.add(curve),
        coalesceKey: 'add-curve:${curve.id}');
  }

  void _deleteCustomCurve(String curveId) {
    if (_presentation == null) return;
    _mutate(
        () => _presentation!.customCurves
            .removeWhere((c) => c.id == curveId),
        coalesceKey: 'delete-curve:$curveId');
  }

  Widget _buildTitleEditor() {
    return SizedBox(
      width: 150,
      height: 26,
      child: TextField(
        autofocus: true,
        controller: TextEditingController(text: _presentation?.title ?? ''),
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: Colors.grey[850],
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(7),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(7),
            borderSide: const BorderSide(color: Colors.blueAccent),
          ),
        ),
        onSubmitted: (value) {
          setState(() => _isEditingTitle = false);
          final trimmed = value.trim();
          if (trimmed.isNotEmpty && _presentation != null) {
            setState(() => _presentation!.title = trimmed);
          }
        },
      ),
    );
  }

  Future<void> _preventWindowCloseWhileDirty() async {
    try {
      await windowManager.ensureInitialized();
      await windowManager.setPreventClose(true);
    } catch (_) {}
  }

  /// Asks what to do with unsaved edits. Returns true when it is safe to
  /// leave the editor.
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
        await _writeDeck(_lastDeckSaveMode);
        return !_hasUnsavedChanges;
      case 'discard':
        setState(() =>
            _lastSavedState = jsonEncode(_presentation?.toJson()));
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

  Future<void> _openFromDisk() async {
    if (_filePath.endsWith('.sldeck')) {
      await _openDeckFile(_filePath);
      return;
    }
    final loaded = await _documentStorage.load(File(_filePath));
    if (!mounted || loaded == null) return;
    RecentDecksStore.instance.record(_filePath, loaded.title);
    setState(() {
      _presentation = loaded;
      if (_presentation!.slides.isNotEmpty) {
        _currentSlide = _presentation!.slides.first;
      }
    });
    _scheduleSlidePreviewCapture();
  }

  Widget _buildAddSlideCard() {
    return InkWell(
      onTap: _addNewSlide,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 156,
        height: 88,
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
        child: CustomPaint(
          painter: DashedRectPainter(color: Colors.blueAccent),
          child: const Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add, color: Colors.blueAccent, size: 20),
                SizedBox(width: 6),
                Text(
                  'Add Slide',
                  style: TextStyle(
                    color: Colors.blueAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Offset _globalToCanvas(Offset global) {
    final RenderBox? box =
        _canvasRepaintKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return Offset.zero;
    return box.globalToLocal(global);
  }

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
        return TextElement(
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



  Widget? _buildMultiSelectionOverlay() {
    if (_currentSlide == null || _selectedElementIds.length < 2) return null;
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
            border: Border.all(color: Colors.blueAccent, width: 1.5),
            color: Colors.blueAccent.withValues(alpha: 0.05),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final multiOverlay = _buildMultiSelectionOverlay();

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
          backgroundColor: const Color(0xFF131316),
          body: Column(
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1C21),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Back to home',
                        icon: const Icon(Icons.arrow_back_ios_new, size: 16),
                        onPressed: () =>
                            Navigator.of(context).pushReplacementNamed('/'),
                      ),
                      const SizedBox(width: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 150),
                        child: _isEditingTitle ? _buildTitleEditor() : InkWell(
                          onTap: () => setState(() => _isEditingTitle = true),
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    _presentation?.title ?? 'Presentation',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(Icons.edit_outlined,
                                    size: 12,
                                    color:
                                        Colors.white.withValues(alpha: 0.4)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const VerticalDivider(width: 14, thickness: 1, indent: 10, endIndent: 10),
                IconButton(
                  tooltip: _toolHint('Select Tool', 'selectTool'),
                  icon: Icon(Icons.near_me,
                      size: 20,
                      color:
                          _activeTool == CanvasTool.select ? Colors.blueAccent : null),
                  onPressed: () => setState(() => _activeTool = CanvasTool.select),
                ),
                IconButton(
                  tooltip: "${_toolHint('Text Tool', 'textTool')}: drag on canvas to place",
                  icon: Icon(Icons.title,
                      size: 20,
                      color: _activeTool == CanvasTool.text ? Colors.blueAccent : null),
                  onPressed: () => setState(() => _activeTool = CanvasTool.text),
                ),
                IconButton(
                  tooltip: "${_toolHint('Pen Tool', 'penTool')}: draw freehand",
                  icon: Icon(Icons.edit,
                      size: 20,
                      color: _activeTool == CanvasTool.pen ? Colors.blueAccent : null),
                  onPressed: () => setState(() => _activeTool = CanvasTool.pen),
                ),
                PopupMenuButton<String>(
                  tooltip: _toolHint('Image Tools', 'imageTool'),
                  icon: Icon(Icons.image_outlined,
                      size: 20,
                      color: _activeTool == CanvasTool.image ? Colors.blueAccent : null),
                  onSelected: (choice) {
                    switch (choice) {
                      case 'disk':
                        _addImageFromDisk();
                      case 'url':
                        _addImageFromUrl();
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'disk',
                      child: ListTile(
                        leading: Icon(Icons.folder_open, size: 18),
                        title: Text('Upload from disk'),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'url',
                      child: ListTile(
                        leading: Icon(Icons.link, size: 18),
                        title: Text('Insert from URL'),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
                PopupMenuButton<String>(
                  tooltip: "${_toolHint('Shapes', 'shapeTool')} ${AppShortcuts.key('circleTool').keyLabel.toUpperCase()} ${AppShortcuts.key('triangleTool').keyLabel.toUpperCase()} ${AppShortcuts.key('starTool').keyLabel.toUpperCase()} ${AppShortcuts.key('lineTool').keyLabel.toUpperCase()} ${AppShortcuts.key('arrowTool').keyLabel.toUpperCase()}: pick one, then drag on canvas",
                  icon: Icon(Icons.rectangle_outlined,
                      size: 20,
                      color: _activeTool != CanvasTool.select &&
                              _activeTool != CanvasTool.text &&
                              _activeTool != CanvasTool.image &&
                              _activeTool != CanvasTool.pen
                          ? Colors.blueAccent
                          : null),
                  onSelected: (shapeType) {
                    setState(() => _activeTool = CanvasTool.values
                        .firstWhere((tool) => tool.name == shapeType));
                  },
                  itemBuilder: (context) => [
                    for (final type in const [
                      'rectangle', 'circle', 'triangle', 'star', 'line', 'arrow'
                    ])
                      PopupMenuItem(
                        value: type,
                        child: Row(
                          children: [
                            SizedBox(
                              width: 26,
                              height: 20,
                              child: CustomPaint(
                                painter: ShapePainter(
                                  shapeType: type,
                                  fillColor: Colors.white70,
                                  strokeColor: Colors.white70,
                                  strokeWidth:
                                      type == 'line' || type == 'arrow' ? 2 : 0,
                                  cornerRadius: 2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              type[0].toUpperCase() + type.substring(1),
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),

                IconButton(
                  tooltip: AppShortcuts.hint('undo', 'Undo'),
                  icon: const Icon(Icons.undo, size: 20),
                  onPressed: _history.canUndo ? _undoLastChange : null,
                ),
                IconButton(
                  tooltip: AppShortcuts.hint('redo', 'Redo'),
                  icon: const Icon(Icons.redo, size: 20),
                  onPressed: _history.canRedo ? _redoLastChange : null,
                ),

                      const VerticalDivider(width: 14, thickness: 1, indent: 10, endIndent: 10),
                IconButton(
                  tooltip: AppShortcuts.hint('present', 'Present full screen'),
                  icon: const Icon(Icons.play_arrow_rounded, size: 22, color: Colors.greenAccent),
                  onPressed: _startPresentation,
                ),
                PopupMenuButton<String>(
                  tooltip: 'File',
                  icon: const Icon(Icons.folder_outlined, size: 20),
                  onSelected: (choice) {
                    switch (choice) {
                      case 'save':
                        _savePresentation();
                      case 'save-full':
                        _writeDeck(DeckSaveMode.full);
                      case 'save-light':
                        _writeDeck(DeckSaveMode.light);
                      case 'open':
                        _openFromDisk();
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'save',
                      height: 36,
                      child: Row(
                        children: [
                          const Icon(Icons.save_outlined, size: 16),
                          const SizedBox(width: 10),
                          Text(AppShortcuts.hint('save', 'Save'),
                              style: const TextStyle(fontSize: 13)),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'open',
                      height: 36,
                      child: Row(
                        children: [
                          Icon(Icons.file_open_outlined, size: 16),
                          SizedBox(width: 10),
                          Text('Open file...', style: TextStyle(fontSize: 13)),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'save-full',
                      height: 36,
                      child: Row(
                        children: [
                          Icon(Icons.folder_zip_outlined, size: 16),
                          SizedBox(width: 10),
                          Text('Save as full deck', style: TextStyle(fontSize: 13)),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'save-light',
                      height: 36,
                      child: Row(
                        children: [
                          Icon(Icons.description_outlined, size: 16),
                          SizedBox(width: 10),
                          Text('Save as light document', style: TextStyle(fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Row(
            mainAxisAlignment: MainAxisAlignment.start,

            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left Sidebar - Slides Preview List (Animated Collapsible)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.fastOutSlowIn,
                width: _isSlidesOpen ? 184.0 : 44.0,
                margin: const EdgeInsets.fromLTRB(10, 8, 0, 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1C21),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRect(
                  child: OverflowBox(
                    minWidth: 44.0,
                    maxWidth: 184.0,
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: _isSlidesOpen ? 184.0 : 44.0,
                      child: _isSlidesOpen
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12.0, vertical: 8.0),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        'Slides',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.chevron_left,
                                            color: Colors.grey),
                                        tooltip: 'Minimize Slides',
                                        onPressed: () {
                                          setState(() => _isSlidesOpen = false);
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: SingleChildScrollView(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                  ReorderableListView.builder(
                                    primary: false,
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    buildDefaultDragHandles: false,
                                    itemCount:
                                        (_presentation?.slides.length ?? 0),
                                    onReorder: (oldIndex, newIndex) {
                                      final target =
                                          newIndex > oldIndex
                                              ? newIndex - 1
                                              : newIndex;
                                      _reorderSlide(oldIndex, target);
                                    },
                                    proxyDecorator: (child, index, animation) =>
                                        AnimatedBuilder(
                                      animation: animation,
                                      builder: (context, _) => Material(
                                        color: Colors.transparent,
                                        child: Transform.scale(
                                          scale:
                                              1.0 + 0.04 * animation.value,
                                          child: child,
                                        ),
                                      ),
                                    ),
                                    itemBuilder: (context, index) {
                                      final slide =
                                          _presentation!.slides[index];
                                      return ReorderableDragStartListener(
                                        key: ValueKey(slide.id),
                                        index: index,
                                        child: SlidePreviewCard(
                                          slide: slide,
                                          index: index,
                                          isSelected: slide == _currentSlide,
                                          canMoveUp: index > 0,
                                          canMoveDown: index <
                                              (_presentation?.slides.length ??
                                                      0) -
                                                  1,
                                          onSelect: () {
                                            setState(() {
                                              _currentSlide = slide;
                                              _selectedElementIds.clear();
                                            });
                                            _scheduleSlidePreviewCapture();
                                          },
                                          onDuplicate: () =>
                                              _duplicateSlide(index),
                                          onMove: (target) =>
                                              _reorderSlide(index, target),
                                          onDelete: () {
                                            _mutate(() {
                                              _presentation!.slides
                                                  .removeAt(index);
                                              if (_currentSlide == slide &&
                                                  _presentation!
                                                      .slides.isNotEmpty) {
                                                _currentSlide = _presentation!
                                                    .slides.first;
                                              }
                                            }, coalesceKey: 'delete-slide');
                                            _scheduleSlidePreviewCapture();
                                          },
                                        ),
                                      );
                                    },
                                  ),
                                        _buildAddSlideCard(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              children: [
                                const SizedBox(height: 8),
                                IconButton(
                                  icon: const Icon(Icons.slideshow,
                                      color: Colors.blueAccent),
                                  tooltip: 'Expand Slides',
                                  onPressed: () {
                                    setState(() => _isSlidesOpen = true);
                                  },
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),

              // Main Editor Canvas Workspace
              Expanded(
                child: Stack(
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _deselectAllElements,
                      child: Container(
                        color: Colors.transparent,
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                        child: Listener(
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
                          child: SizedBox(
                            width: 1600,
                            height: 900,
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
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color:
                                        Colors.blueAccent.withValues(alpha: 0.5),
                                    width: 1.5,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black54,
                                      blurRadius: 12,
                                      offset: Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: RepaintBoundary(
                                    key: _canvasRepaintKey,
                                    child: Stack(
                                      children: [
                                        // Rubber-band selection bed: only
                                        // reachable where no element sits.
                                        Positioned.fill(
                                          child: IgnorePointer(
                                            ignoring:
                                                _activeTool != CanvasTool.select,
                                            child: GestureDetector(
                                              behavior:
                                                  HitTestBehavior.opaque,
                                              onPanStart: _onMarqueePanStart,
                                              onPanUpdate: _onMarqueePanUpdate,
                                              onPanEnd: _onMarqueePanEnd,
                                              child: const SizedBox.expand(),
                                            ),
                                          ),
                                        ),
                                        if (_currentSlide != null)
                                          ..._currentSlide!.elements.map(
                                            (element) => ElementWidget(
                                              key: ValueKey(element.id),
                                              element: element,
                                              isSelected: _selectedElementIds
                                                  .contains(element.id),
                                              onSelect: () =>
                                                  _handleElementSelection(
                                                      element.id),
                                              onUpdate: (updated) {
                                                _mutate(
                                                  () => _currentSlide
                                                      ?.updateElement(updated),
                                                  coalesceKey:
                                                      'edit:${element.id}',
                                                );
                                                _scheduleSlidePreviewCapture();
                                              },
                                            ),
                                          ),
                                        // ignore: use_null_aware_elements
                                        if (multiOverlay != null) multiOverlay,
                                        if (_activeColorSampler != null)
                                          Positioned.fill(
                                            child: EyedropperOverlay(
                                              sampler: _activeColorSampler!,
                                              onPick: _applyPickedColor,
                                              onCancel: _cancelColorPick,
                                            ),
                                          ),

                                        // Rubber-band rectangle preview.
                                        if (_marqueeStart != null &&
                                            _marqueeCurrent != null)
                                          Positioned(
                                            left: math.min(_marqueeStart!.dx,
                                                _marqueeCurrent!.dx),
                                            top: math.min(_marqueeStart!.dy,
                                                _marqueeCurrent!.dy),
                                            width: (_marqueeCurrent!.dx -
                                                    _marqueeStart!.dx)
                                                .abs(),
                                            height: (_marqueeCurrent!.dy -
                                                    _marqueeStart!.dy)
                                                .abs(),
                                            child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                border: Border.all(
                                                    color: Colors.blueAccent,
                                                    width: 1),
                                                color: Colors.blueAccent
                                                    .withValues(alpha: 0.06),
                                              ),
                                            ),
                                          ),
                                        // Creation layer: intercepts drags
                                        // only while a drawing tool is
                                        // armed, so select mode stays clean.
                                        Positioned.fill(
                                          child: IgnorePointer(
                                            ignoring:
                                                !_activeTool.isCreationTool,
                                            child: GestureDetector(
                                              behavior:
                                                  HitTestBehavior.opaque,
                                              onPanStart: _onCreationPanStart,
                                              onPanUpdate:
                                                  _onCreationPanUpdate,
                                              onPanEnd: _onCreationPanEnd,
                                              child: _penPoints.isNotEmpty
                                                  ? SizedBox.expand(
                                                      child: CustomPaint(
                                                          painter:
                                                              _PenPreviewPainter(
                                                                  points:
                                                                      _penPoints)))
                                                  : const SizedBox.expand(),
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
                          isVisible: _selectedElementIds.length >= 2,
                          onAlign: _alignSelectedElements,
                        ),
                      ),
                    ),

                    // Bottom-right zoom HUD.
                    Positioned(
                      right: 16,
                      bottom: 16,
                      child: ZoomHud(transformationController: _zoomController),
                    ),
                  ],
                ),
              ),

              // Right Sidebar - Property Inspector (hosts layers view)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.fastOutSlowIn,
                width: _isPropertiesOpen ? 264.0 : 44.0,
                margin: const EdgeInsets.fromLTRB(0, 8, 10, 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1C21),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRect(
                  child: OverflowBox(
                    minWidth: 40.0,
                    maxWidth: 264.0,
                    alignment: Alignment.topRight,
                    child: SizedBox(
                      width: _isPropertiesOpen ? 264.0 : 44.0,
                      child: _isPropertiesOpen
                          ? PropertyInspector(
                              animationsPanel:
                                  ElementAnimationsPanel(
                                slide: _currentSlide,
                                selectedElementId: _selectedElementIds.length == 1
                                    ? _selectedElementIds.first
                                    : null,
                                selectedLabel: _selectedElementLabel(),
                                onAddAnimation: _addAnimationForSelection,
                                onTriggerChanged: (animId, trigger) =>
                                    _updateAnimation(animId, (a) =>
                                        a.copyWith(trigger: trigger)),
                                onTimingChanged: (animId, delay, duration) =>
                                    _updateAnimation(animId, (a) =>
                                        a.copyWith(delayMs: delay, durationMs: duration)),
                                onDelete: _deleteAnimation,
                                customCurves: _presentation?.customCurves ?? const [],
                                nextSlideElements: _nextSlideElements(),
                                morphLinks: _currentSlide?.morphLinks ?? const {},
                                onSetMorphLink: (fromId, toId) {
                                  if (toId == null) {
                                    _currentSlide?.morphLinks.remove(fromId);
                                  } else {
                                    _currentSlide?.morphLinks[fromId] = toId;
                                  }
                                },
                                onEasingChanged: _setAnimationEasing,
                                onCreateCurve: _addCustomCurve,
                                onDeleteCurve: _deleteCustomCurve,
                                onOpenCurveEditor: () {
                                  if (_presentation == null) return;
                                  CurveManagerDialog.show(
                                    context,
                                    customCurves: _presentation!.customCurves,
                                    onCreate: _addCustomCurve,
                                    onDelete: _deleteCustomCurve,
                                  );
                                },
                              ),
                              layersPanel: ElementLayersPanel(
                                elements:
                                    _currentSlide?.elements ?? const [],
                                selectedIds: _selectedElementIds.toList(),
                                onSelect: (id) =>
                                    _handleElementSelection(id),
                                onRename: _renameElement,
                                onReorder: _reorderElements,
                                onDuplicate: _duplicateElementById,
                                onDelete: _deleteElementById,
                              ),
                              selectionCount: _selectedElementIds.length,
                              selectedElement:
                                  (_selectedElementIds.isNotEmpty && _currentSlide != null)
                                      ? _currentSlide!.elements.firstWhere(
                                          (e) => e.id == _selectedElementIds.last,
                                          orElse: () => TextElement(id: '', text: ''),
                                        )
                                      : null,
                              onUpdate: (updated) {
                                _mutate(
                                  () => _currentSlide?.updateElement(updated),
                                  coalesceKey: 'inspector:${updated.id}',
                                );
                                _scheduleSlidePreviewCapture();
                              },
                              onStartCanvasColorPick: (isStroke) {
                                final String? targetId =
                                    _selectedElementIds.isNotEmpty
                                        ? _selectedElementIds.last
                                        : null;
                                if (targetId != null) {
                                  _startCanvasColorPick(targetId, isStroke);
                                }
                              },
                              onPickLocalImage: () {
                                final String? targetId =
                                    _selectedElementIds.isNotEmpty
                                        ? _selectedElementIds.last
                                        : null;
                                if (targetId != null) _pickLocalImage(targetId);
                              },
                              onMinimize: () {
                                setState(() => _isPropertiesOpen = false);
                              },
                              onBringToFront: () {
                                if (_selectedElementIds.isNotEmpty) {
                                  setState(() {
                                    for (final id in _selectedElementIds) {
                                      _currentSlide?.bringToFront(id);
                                    }
                                  });
                                }
                              },
                              onBringForward: () {
                                if (_selectedElementIds.isNotEmpty) {
                                  setState(() {
                                    for (final id in _selectedElementIds) {
                                      _currentSlide?.bringForward(id);
                                    }
                                  });
                                }
                              },
                              onSendBackward: () {
                                if (_selectedElementIds.isNotEmpty) {
                                  setState(() {
                                    for (final id in _selectedElementIds) {
                                      _currentSlide?.sendBackward(id);
                                    }
                                  });
                                }
                              },
                              onSendToBack: () {
                                if (_selectedElementIds.isNotEmpty) {
                                  setState(() {
                                    for (final id in _selectedElementIds) {
                                      _currentSlide?.sendToBack(id);
                                    }
                                  });
                                }
                              },
                              onDeleteSelected: _deleteSelectedElements,
                              onSlideBackgroundChanged: (hex) {
                                final presentation = _presentation;
                                if (presentation == null) return;
                                _mutate(
                                  () {
                                    for (final slide
                                        in presentation.slides) {
                                      slide.backgroundColorHex = hex;
                                    }
                                  },
                                  coalesceKey: 'slide-bg',
                                );
                                _scheduleSlidePreviewCapture();
                              },
                            )
                          : Column(
                              children: [
                                const SizedBox(height: 8),
                                IconButton(
                                  icon: const Icon(Icons.tune, color: Colors.blueAccent),
                                  tooltip: 'Expand Properties',
                                  onPressed: () {
                                    setState(() => _isPropertiesOpen = true);
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.layers_outlined,
                                      size: 19, color: Colors.grey),
                                  tooltip: 'Show Layers',
                                  onPressed: () =>
                                      setState(() => _isPropertiesOpen = true),
                                ),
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
     ),
        ),
      ),
    ),
    );
  }
}

extension _ElementCopyExtension on Element {
  Element _copyWithId(String newId) => copyWithId(newId);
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
        ..color = Colors.blueAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _PenPreviewPainter oldDelegate) =>
      oldDelegate.points.length != points.length;
}
