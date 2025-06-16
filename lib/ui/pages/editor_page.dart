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
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: MediaQuery.of(context).size.width * 0.175,
            height: MediaQuery.of(context).size.height * .95,
            color: Colors.grey[900],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Text(
                    'Slides',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: (_presentation?.slides.length ?? 0) + 1,
                    itemBuilder: (context, index) {
                      final slidesCount = _presentation?.slides.length ?? 0;
                      if (index == slidesCount) {
                        return _buildAddSlideCard();
                      }

                      final slide = _presentation!.slides[index];
                      return ListTile(
                        title: Text('${index + 1}. ${slide.title}'),
                        subtitle: Text('${slide.elements.length} elements'),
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
            ),
          ),
          SizedBox(width: MediaQuery.of(context).size.width * 0.025),

          Container(
            width: MediaQuery.of(context).size.width * 0.775,
            height: MediaQuery.of(context).size.height * 0.95,
            color: Colors.grey[900],
            child: Stack(
              children: [
                if (_currentSlide != null)
                  ..._currentSlide!.elements.map(
                    (element) => ElementWidget(
                      element: element,
                      isSelected: _selectedElementId == element.id,
                      onSelect: () =>
                          setState(() => _selectedElementId = element.id),
                      onUpdate: (updated) {
                        setState(() => _currentSlide?.updateElement(updated));
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
