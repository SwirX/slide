import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:slide/core/services/document_storage.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/components/dashed_rect.dart';
import 'package:slide/ui/components/element_widget.dart';
import 'package:slide/ui/components/property_inspector.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  final DocumentStorage _documentStorage = DocumentStorage();
  final String _filePath = '/home/swirx/tmp/presentation.json';
  final GlobalKey _canvasRepaintKey = GlobalKey();
  Timer? _previewDebounceTimer;
  Presentation? _presentation;
  Slide? _currentSlide;
  final Set<String> _selectedElementIds = {};
  final List<Element> _clipboardElements = [];
  bool _isSlidesOpen = true;
  bool _isPropertiesOpen = true;

  @override
  void initState() {
    super.initState();
    _loadPresentation();
  }

  @override
  void dispose() {
    _previewDebounceTimer?.cancel();
    super.dispose();
  }

  void _scheduleSlidePreviewCapture() {
    _previewDebounceTimer?.cancel();
    _previewDebounceTimer = Timer(const Duration(seconds: 3), () async {
      await _captureSlidePreview();
    });
  }

  Future<void> _captureSlidePreview() async {
    try {
      final RenderRepaintBoundary? boundary = _canvasRepaintKey.currentContext
          ?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary != null && _currentSlide != null) {
        final ui.Image image = await boundary.toImage(pixelRatio: 0.25);
        final ByteData? byteData =
            await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData != null && mounted) {
          setState(() {
            _currentSlide!.thumbnailBytes = byteData.buffer.asUint8List();
          });
        }
      }
    } catch (_) {}
  }

  void _loadPresentation() {
    File file = File(_filePath);
    if (file.existsSync()) {
      _documentStorage.load(file).then((loadedPresentation) {
        setState(() {
          _presentation = loadedPresentation;
          if (_presentation != null && _presentation!.slides.isNotEmpty) {
            _currentSlide = _presentation!.slides.first;
          }
        });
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
    }
  }

  void _deselectAllElements() {
    if (_currentSlide != null) {
      for (final id in _selectedElementIds.toList()) {
        final index = _currentSlide!.elements.indexWhere((e) => e.id == id);
        if (index != -1) {
          final element = _currentSlide!.elements[index];
          if (element is TextElement && element.text.trim().isEmpty) {
            _currentSlide!.removeElement(id);
          }
        }
      }
    }
    setState(() {
      _selectedElementIds.clear();
    });
  }

  void _handleElementSelection(String elementId) {
    final isMultiSelect = HardwareKeyboard.instance.isShiftPressed ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;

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

  void _savePresentation() {
    if (_presentation != null) {
      _documentStorage.save(_presentation!, _filePath);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Presentation saved!')),
      );
    }
  }

  void _deleteSelectedElements() {
    if (_currentSlide == null || _selectedElementIds.isEmpty) return;
    setState(() {
      for (final id in _selectedElementIds.toList()) {
        _currentSlide!.removeElement(id);
      }
      _selectedElementIds.clear();
    });
  }

  void _duplicateSelectedElements() {
    if (_currentSlide == null || _selectedElementIds.isEmpty) return;
    final List<String> newIds = [];
    setState(() {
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
    });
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

      setState(() {
        for (final el in selected) {
          _currentSlide!.removeElement(el.id);
        }
        _currentSlide!.addElement(group);
        _selectedElementIds.clear();
        _selectedElementIds.add(newGroupId);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Elements grouped (Ctrl+G)')),
      );
    }
  }

  void _ungroupSelectedElements() {
    if (_currentSlide == null || _selectedElementIds.isEmpty) return;
    final List<String> newSelected = [];
    setState(() {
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
    });
  }

  void _pasteElements() {
    if (_currentSlide == null || _clipboardElements.isEmpty) return;
    final List<String> newIds = [];
    setState(() {
      for (final element in _clipboardElements) {
        final newId = UniqueKey().toString();
        final pasted = _duplicateWithOffset(element, newId, 20.0, 20.0);
        _currentSlide!.addElement(pasted);
        newIds.add(newId);
      }
      _selectedElementIds.clear();
      _selectedElementIds.addAll(newIds);
    });
  }

  void _nudgeSelected(double dx, double dy) {
    if (_currentSlide == null || _selectedElementIds.isEmpty) return;
    setState(() {
      for (final id in _selectedElementIds) {
        final index = _currentSlide!.elements.indexWhere((e) => e.id == id);
        if (index != -1) {
          final e = _currentSlide!.elements[index];
          final box = _getBoundingBox(e);
          final updated = _copyBox(e, [box[0] + dx, box[1] + dy, box[2], box[3]]);
          _currentSlide!.updateElement(updated);
        }
      }
    });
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
    }
    return element;
  }

  List<double> _getBoundingBox(Element element) {
    if (element is TextElement) return element.boundingBox;
    if (element is ImageElement) return element.boundingBox;
    if (element is ShapeElement) return element.boundingBox;
    return [0, 0, 100, 100];
  }

  Element _copyBox(Element element, List<double> box) {
    if (element is TextElement) return element.copyWith(boundingBox: box);
    if (element is ImageElement) return element.copyWith(boundingBox: box);
    if (element is ShapeElement) return element.copyWith(boundingBox: box);
    return element;
  }

  void _addNewSlide() {
    if (_presentation != null) {
      setState(() {
        final newSlide = Slide(
          id: UniqueKey().toString(),
          title: 'Slide ${_presentation!.slides.length + 1}',
          elements: [],
        );
        _presentation!.slides.add(newSlide);
        _currentSlide = newSlide;
      });
    }
  }

  void _deleteCurrentSlide() {
    if (_presentation != null && _presentation!.slides.isNotEmpty) {
      setState(() {
        _presentation!.slides.removeWhere((s) => s.id == _currentSlide?.id);
        _currentSlide = _presentation!.slides.isNotEmpty
            ? _presentation!.slides.last
            : null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Slide deleted.')),
      );
    }
  }

  Future<void> _deleteFile() async {
    final deleted = await _documentStorage.deleteFile(_filePath);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            deleted ? 'File deleted successfully!' : 'File does not exist.',
          ),
        ),
      );
    }
  }

  Widget _buildAddSlideCard() {
    return InkWell(
      onTap: _addNewSlide,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 70,
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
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

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyG, control: true): _groupSelectedElements,
        const SingleActivator(LogicalKeyboardKey.keyG, meta: true): _groupSelectedElements,
        const SingleActivator(LogicalKeyboardKey.keyG, control: true, shift: true): _ungroupSelectedElements,
        const SingleActivator(LogicalKeyboardKey.keyG, meta: true, shift: true): _ungroupSelectedElements,
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): _savePresentation,
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): _savePresentation,
        const SingleActivator(LogicalKeyboardKey.keyD, control: true): _duplicateSelectedElements,
        const SingleActivator(LogicalKeyboardKey.keyD, meta: true): _duplicateSelectedElements,
        const SingleActivator(LogicalKeyboardKey.keyC, control: true): _copySelectedElements,
        const SingleActivator(LogicalKeyboardKey.keyC, meta: true): _copySelectedElements,
        const SingleActivator(LogicalKeyboardKey.keyV, control: true): _pasteElements,
        const SingleActivator(LogicalKeyboardKey.keyV, meta: true): _pasteElements,
        const SingleActivator(LogicalKeyboardKey.delete): _deleteSelectedElements,
        const SingleActivator(LogicalKeyboardKey.backspace): _deleteSelectedElements,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _nudgeSelected(-1, 0),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _nudgeSelected(1, 0),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _nudgeSelected(0, -1),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _nudgeSelected(0, 1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true): () => _nudgeSelected(-10, 0),
        const SingleActivator(LogicalKeyboardKey.arrowRight, shift: true): () => _nudgeSelected(10, 0),
        const SingleActivator(LogicalKeyboardKey.arrowUp, shift: true): () => _nudgeSelected(0, -10),
        const SingleActivator(LogicalKeyboardKey.arrowDown, shift: true): () => _nudgeSelected(0, 10),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  IconButton(
                    tooltip: 'Save Presentation (Ctrl+S)',
                    icon: const Icon(Icons.save),
                    onPressed: _savePresentation,
                  ),
                  IconButton(
                    tooltip: 'Open Presentation',
                    icon: const Icon(Icons.file_open),
                    onPressed: () async {
                      final loaded = await _documentStorage.load(File(_filePath));
                      if (!context.mounted) return;
                      if (loaded != null) {
                        setState(() {
                          _presentation = loaded;
                          if (_presentation!.slides.isNotEmpty) {
                            _currentSlide = _presentation!.slides.first;
                          }
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Loaded from file!')),
                        );
                      }
                    },
                  ),
                  IconButton(
                    tooltip: 'Delete File from Disk',
                    icon: const Icon(Icons.delete_forever, color: Colors.redAccent),
                    onPressed: _deleteFile,
                  ),

                  const VerticalDivider(width: 24, thickness: 1, indent: 10, endIndent: 10),

                  IconButton(
                    tooltip: 'Add New Slide',
                    icon: const Icon(Icons.add_to_photos),
                    onPressed: _addNewSlide,
                  ),
                  IconButton(
                    tooltip: 'Delete Current Slide',
                    icon: const Icon(Icons.delete_sweep, color: Colors.orangeAccent),
                    onPressed: _deleteCurrentSlide,
                  ),

                  const VerticalDivider(width: 24, thickness: 1, indent: 10, endIndent: 10),

                  IconButton(
                    tooltip: 'Add Text Element',
                    icon: const Icon(Icons.title),
                    onPressed: () {
                      if (_currentSlide != null) {
                        final newEl = TextElement(
                          id: UniqueKey().toString(),
                          text: 'New Text',
                        );
                        setState(() {
                          _currentSlide!.elements.add(newEl);
                          _selectedElementIds.clear();
                          _selectedElementIds.add(newEl.id);
                        });
                      }
                    },
                  ),
                  IconButton(
                    tooltip: 'Add Image Element',
                    icon: const Icon(Icons.image),
                    onPressed: () {
                      if (_currentSlide != null) {
                        final newEl = ImageElement(
                          id: UniqueKey().toString(),
                          imageUrl: 'https://picsum.photos/300/150',
                        );
                        setState(() {
                          _currentSlide!.elements.add(newEl);
                          _selectedElementIds.clear();
                          _selectedElementIds.add(newEl.id);
                        });
                      }
                    },
                  ),
                  IconButton(
                    tooltip: 'Add Shape Element',
                    icon: const Icon(Icons.category),
                    onPressed: () {
                      if (_currentSlide != null) {
                        final newEl = ShapeElement(
                          id: UniqueKey().toString(),
                          shapeType: 'rectangle',
                        );
                        setState(() {
                          _currentSlide!.elements.add(newEl);
                          _selectedElementIds.clear();
                          _selectedElementIds.add(newEl.id);
                        });
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          body: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left Sidebar - Slides List (Animated Collapsible)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.fastOutSlowIn,
                width: _isSlidesOpen ? 180.0 : 40.0,
                color: Colors.grey[900],
                child: ClipRect(
                  child: OverflowBox(
                    minWidth: 40.0,
                    maxWidth: 180.0,
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: _isSlidesOpen ? 180.0 : 40.0,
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
                                  child: ListView.builder(
                                    itemCount:
                                        (_presentation?.slides.length ?? 0) + 1,
                                    itemBuilder: (context, index) {
                                      final slidesCount =
                                          _presentation?.slides.length ?? 0;
                                      if (index == slidesCount) {
                                        return _buildAddSlideCard();
                                      }

                                      final slide = _presentation!.slides[index];
                                      return ListTile(
                                        title: Text('${index + 1}. ${slide.title}'),
                                        subtitle: Text(
                                            '${slide.elements.length} elements'),
                                        selected: slide == _currentSlide,
                                        onTap: () {
                                          setState(() {
                                            _currentSlide = slide;
                                          });
                                        },
                                      );
                                    },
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
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _deselectAllElements,
                  child: Container(
                    color: Colors.grey[950],
                    padding: const EdgeInsets.all(24.0),
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.grey[850],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.blueAccent.withValues(alpha: 0.5),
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
                                  if (_currentSlide != null)
                                    ..._currentSlide!.elements.map(
                                      (element) => ElementWidget(
                                        key: ValueKey(element.id),
                                        element: element,
                                        isSelected: _selectedElementIds
                                            .contains(element.id),
                                        onSelect: () => _handleElementSelection(
                                            element.id),
                                        onUpdate: (updated) {
                                          setState(() => _currentSlide
                                              ?.updateElement(updated));
                                          _scheduleSlidePreviewCapture();
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Right Sidebar - Property Inspector (Animated Collapsible)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.fastOutSlowIn,
                width: _isPropertiesOpen ? 220.0 : 40.0,
                color: Colors.grey[850],
                child: ClipRect(
                  child: OverflowBox(
                    minWidth: 40.0,
                    maxWidth: 220.0,
                    alignment: Alignment.topRight,
                    child: SizedBox(
                      width: _isPropertiesOpen ? 220.0 : 40.0,
                      child: _isPropertiesOpen
                          ? PropertyInspector(
                              selectedElement:
                                  (_selectedElementIds.isNotEmpty && _currentSlide != null)
                                      ? _currentSlide!.elements.firstWhere(
                                          (e) => e.id == _selectedElementIds.last,
                                          orElse: () => TextElement(id: '', text: ''),
                                        )
                                      : null,
                              onUpdate: (updated) {
                                setState(() {
                                  _currentSlide?.updateElement(updated);
                                });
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
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension _ElementCopyExtension on Element {
  Element _copyWithId(String newId) {
    final e = this;
    if (e is TextElement) {
      return TextElement(
        id: newId,
        text: e.text,
        fontSize: e.fontSize,
        fontFamily: e.fontFamily,
        boundingBox: List<double>.from(e.boundingBox),
        rotation: e.rotation,
        cornerRadius: e.cornerRadius,
      );
    } else if (e is ImageElement) {
      return ImageElement(
        id: newId,
        imageUrl: e.imageUrl,
        boundingBox: List<double>.from(e.boundingBox),
        rotation: e.rotation,
        cornerRadius: e.cornerRadius,
      );
    } else if (e is ShapeElement) {
      return ShapeElement(
        id: newId,
        shapeType: e.shapeType,
        boundingBox: List<double>.from(e.boundingBox),
        rotation: e.rotation,
        cornerRadius: e.cornerRadius,
      );
    }
    return e;
  }
}
