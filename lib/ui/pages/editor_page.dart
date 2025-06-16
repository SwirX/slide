import 'dart:io';

import 'package:flutter/material.dart';
import 'package:slide/core/services/document_storage.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  final DocumentStorage _documentStorage = DocumentStorage();
  Presentation? _presentation;
  Slide? _currentSlide;
  String? _selectedElementId;
  Offset? _dragStartGlobalPosition;
  double _initialElementX = 0;
  double _initialElementY = 0;

  @override
  void initState() {
    super.initState();
    // Load the presentation data here
    _loadPresentation();
  }

  void _loadPresentation() {
    File file = File('/home/swirx/tmp/presentation.json');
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
      // If the file doesn't exist, create a new presentation
      setState(() {
        _presentation = Presentation(
          id: 'presentation_1',
          title: 'New Presentation',
          slides: [],
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(50.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            IconButton(
              icon: const Icon(Icons.save),
              onPressed: () {
                if (_presentation != null) {
                  _documentStorage.save(
                    _presentation!,
                    '/home/swirx/tmp/presentation.json',
                  );
                }
              },
            ),
            IconButton(
              icon: const Icon(Icons.file_open),
              onPressed: () {
                _documentStorage
                    .load(File('/home/swirx/tmp/presentation.json'))
                    .then((loadedPresentation) {
                      setState(() {
                        _presentation = loadedPresentation;
                        if (_presentation != null &&
                            _presentation!.slides.isNotEmpty) {
                          _currentSlide = _presentation!.slides.first;
                        }
                      });
                    });
              },
            ),
            IconButton(
              icon: const Icon(Icons.text_fields),
              onPressed: () {
                if (_currentSlide != null) {
                  setState(() {
                    _currentSlide!.elements.add(
                      TextElement(id: UniqueKey().toString(), text: 'New Text'),
                    );
                  });
                }
              },
            ),
            IconButton(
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
              icon: const Icon(Icons.shape_line),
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
      body: SingleChildScrollView(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: MediaQuery.of(context).size.width * 0.175,
              height: MediaQuery.of(context).size.height * .95,
              color: Colors.grey[900],
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Slides',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add),
                        onPressed: () {
                          if (_presentation != null) {
                            setState(() {
                              final newSlide = Slide(
                                id: UniqueKey().toString(),
                                title: 'New Slide',
                                elements: [],
                              );
                              _presentation!.slides.add(newSlide);
                              _currentSlide = newSlide;
                            });
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.builder(
                      itemCount: _presentation?.slides.length ?? 0,
                      itemBuilder: (context, index) {
                        final slide = _presentation!.slides[index];
                        return ListTile(
                          title: Text(slide.title),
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
                    ..._currentSlide!.elements.map((element) {
                      if (element is TextElement) {
                        return AnimatedPositioned(
                          duration: const Duration(milliseconds: 150),
                          curve: Curves.easeOutCubic,
                          left: element.boundingBox[0],
                          top: element.boundingBox[1],
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanStart: (details) {
                              _dragStartGlobalPosition = details.globalPosition;
                              _initialElementX = element.boundingBox[0];
                              _initialElementY = element.boundingBox[1];
                              setState(() => _selectedElementId = element.id);
                            },
                            onPanUpdate: (details) {
                              if (_dragStartGlobalPosition == null) return;

                              // Calculate exact distance mouse moved from start of drag
                              final dx =
                                  details.globalPosition.dx -
                                  _dragStartGlobalPosition!.dx;
                              final dy =
                                  details.globalPosition.dy -
                                  _dragStartGlobalPosition!.dy;

                              final updatedElement = element.copyWith(
                                boundingBox: [
                                  _initialElementX + dx,
                                  _initialElementY + dy,
                                  element.boundingBox[2],
                                  element.boundingBox[3],
                                ],
                              );

                              setState(() {
                                _currentSlide?.updateElement(updatedElement);
                              });
                            },
                            onPanEnd: (_) {
                              _dragStartGlobalPosition = null;
                            },
                            child: Container(
                              width: element.boundingBox[2],
                              height: element.boundingBox[3],
                              decoration: BoxDecoration(
                                color: Colors.transparent,
                                border: _selectedElementId == element.id
                                    ? Border.all(color: Colors.blue, width: 2.0)
                                    : null,
                              ),
                              alignment: Alignment.centerLeft,
                              child: Text(
                                element.text,
                                style: TextStyle(
                                  fontSize: element.fontSize.toDouble(),
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        );
                      } else if (element is ImageElement) {
                        return AnimatedPositioned(
                          duration: const Duration(milliseconds: 150),
                          curve: Curves.easeOutCubic,
                          left: element.boundingBox[0],
                          top: element.boundingBox[1],
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanStart: (details) {
                              _dragStartGlobalPosition = details.globalPosition;
                              _initialElementX = element.boundingBox[0];
                              _initialElementY = element.boundingBox[1];
                              setState(() => _selectedElementId = element.id);
                            },
                            onPanUpdate: (details) {
                              if (_dragStartGlobalPosition == null) return;

                              // Calculate exact distance mouse moved from start of drag
                              final dx =
                                  details.globalPosition.dx -
                                  _dragStartGlobalPosition!.dx;
                              final dy =
                                  details.globalPosition.dy -
                                  _dragStartGlobalPosition!.dy;

                              final updatedElement = element.copyWith(
                                boundingBox: [
                                  _initialElementX + dx,
                                  _initialElementY + dy,
                                  element.boundingBox[2],
                                  element.boundingBox[3],
                                ],
                              );

                              setState(() {
                                _currentSlide?.updateElement(updatedElement);
                              });
                            },
                            onPanEnd: (_) {
                              _dragStartGlobalPosition = null;
                            },
                            child: Image.network(
                              element.imageUrl,
                              width: element.boundingBox[2],
                              height: element.boundingBox[3],
                            ),
                          ),
                        );
                      } else if (element is ShapeElement) {
                        return AnimatedPositioned(
                          duration: const Duration(milliseconds: 150),
                          curve: Curves.easeOutCubic,
                          left: element.boundingBox[0],
                          top: element.boundingBox[1],
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanStart: (details) {
                              _dragStartGlobalPosition = details.globalPosition;
                              _initialElementX = element.boundingBox[0];
                              _initialElementY = element.boundingBox[1];
                              setState(() => _selectedElementId = element.id);
                            },
                            onPanUpdate: (details) {
                              if (_dragStartGlobalPosition == null) return;

                              // Calculate exact distance mouse moved from start of drag
                              final dx =
                                  details.globalPosition.dx -
                                  _dragStartGlobalPosition!.dx;
                              final dy =
                                  details.globalPosition.dy -
                                  _dragStartGlobalPosition!.dy;

                              final updatedElement = element.copyWith(
                                boundingBox: [
                                  _initialElementX + dx,
                                  _initialElementY + dy,
                                  element.boundingBox[2],
                                  element.boundingBox[3],
                                ],
                              );

                              setState(() {
                                _currentSlide?.updateElement(updatedElement);
                              });
                            },
                            onPanEnd: (_) {
                              _dragStartGlobalPosition = null;
                            },
                            child: Container(
                              width: element.boundingBox[2],
                              height: element.boundingBox[3],
                              color: Colors.blue,
                            ),
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
