import 'dart:io';

import 'package:flutter/material.dart';
import 'package:slide/core/services/document_storage.dart';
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
  Presentation? _presentation;
  Slide? _currentSlide;
  String? _selectedElementId;
  bool _isSlidesOpen = true;
  bool _isPropertiesOpen = true;

  @override
  void initState() {
    super.initState();
    _loadPresentation();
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

  void _deselectCurrentElement() {
    if (_selectedElementId != null && _currentSlide != null) {
      final index =
          _currentSlide!.elements.indexWhere((e) => e.id == _selectedElementId);
      if (index != -1) {
        final element = _currentSlide!.elements[index];
        if (element is TextElement && element.text.trim().isEmpty) {
          _currentSlide!.removeElement(_selectedElementId!);
        }
      }
    }
    setState(() {
      _selectedElementId = null;
    });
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Slide deleted.')));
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
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              const SizedBox(width: 12),
              IconButton(
                tooltip: 'Save Presentation',
                icon: const Icon(Icons.save),
                onPressed: () {
                  if (_presentation != null) {
                    _documentStorage.save(_presentation!, _filePath);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Presentation saved!')),
                    );
                  }
                },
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

              const VerticalDivider(
                width: 24,
                thickness: 1,
                indent: 10,
                endIndent: 10,
              ),

              IconButton(
                tooltip: 'Add New Slide',
                icon: const Icon(Icons.add_to_photos),
                onPressed: _addNewSlide,
              ),
              IconButton(
                tooltip: 'Delete Current Slide',
                icon: const Icon(
                  Icons.delete_sweep,
                  color: Colors.orangeAccent,
                ),
                onPressed: _deleteCurrentSlide,
              ),

              const VerticalDivider(
                width: 24,
                thickness: 1,
                indent: 10,
                endIndent: 10,
              ),

              IconButton(
                tooltip: 'Add Text Element',
                icon: const Icon(Icons.title),
                onPressed: () {
                  if (_currentSlide != null) {
                    setState(() {
                      _currentSlide!.elements.add(
                        TextElement(
                          id: UniqueKey().toString(),
                          text: 'New Text',
                        ),
                      );
                    });
                  }
                },
              ),
              IconButton(
                tooltip: 'Add Image Element',
                icon: const Icon(Icons.image),
                onPressed: () {
                  if (_currentSlide != null) {
                    setState(() {
                      _currentSlide!.elements.add(
                        ImageElement(
                          id: UniqueKey().toString(),
                          imageUrl: 'https://picsum.photos/300/150',
                        ),
                      );
                    });
                  }
                },
              ),
              IconButton(
                tooltip: 'Add Shape Element',
                icon: const Icon(Icons.category),
                onPressed: () {
                  if (_currentSlide != null) {
                    setState(() {
                      _currentSlide!.elements.add(
                        ShapeElement(
                          id: UniqueKey().toString(),
                          shapeType: 'rectangle',
                        ),
                      );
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
              onTap: _deselectCurrentElement,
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
                        child: Stack(
                          children: [
                            if (_currentSlide != null)
                              ..._currentSlide!.elements.map(
                                (element) => ElementWidget(
                                  element: element,
                                  isSelected: _selectedElementId == element.id,
                                  onSelect: () {
                                    if (_selectedElementId != null &&
                                        _selectedElementId != element.id) {
                                      _deselectCurrentElement();
                                    }
                                    setState(
                                        () => _selectedElementId = element.id);
                                  },
                                  onUpdate: (updated) {
                                    setState(() =>
                                        _currentSlide?.updateElement(updated));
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
                              (_selectedElementId != null && _currentSlide != null)
                                  ? _currentSlide!.elements.firstWhere(
                                      (e) => e.id == _selectedElementId,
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
                            if (_selectedElementId != null) {
                              setState(() {
                                _currentSlide?.bringToFront(_selectedElementId!);
                              });
                            }
                          },
                          onBringForward: () {
                            if (_selectedElementId != null) {
                              setState(() {
                                _currentSlide?.bringForward(_selectedElementId!);
                              });
                            }
                          },
                          onSendBackward: () {
                            if (_selectedElementId != null) {
                              setState(() {
                                _currentSlide?.sendBackward(_selectedElementId!);
                              });
                            }
                          },
                          onSendToBack: () {
                            if (_selectedElementId != null) {
                              setState(() {
                                _currentSlide?.sendToBack(_selectedElementId!);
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
    );
  }
}
