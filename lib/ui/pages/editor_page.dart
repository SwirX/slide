import 'dart:io';
import 'package:flutter/material.dart' hide Element;
import 'package:slide/core/services/document_storage.dart';
import 'package:slide/document/models/element.dart';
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
  final DocumentStorage _storage = DocumentStorage();
  late Presentation _presentation;
  int _selectedSlideIndex = 0;
  String _statusMessage = 'Ready';

  late String _filePath;
  bool _fileExists = false;

  @override
  void initState() {
    super.initState();
    _filePath = '${Directory.systemTemp.path}/presentation.json';
    _presentation = Presentation(
      id: 'pres_1',
      title: 'Demo Presentation',
      slides: [
        Slide(
          id: 'slide_1',
          title: 'Slide 1',
          elements: [
            TextElement(
              id: 'el_text_1',
              text: 'Welcome to Slide',
              fontSize: 24,
            ),
            ImageElement(
              id: 'el_img_1',
              imageUrl: 'https://picsum.photos/300/150',
            ),
            ShapeElement(
              id: 'el_shape_1',
              shapeType: 'Rectangle',
            ),
          ],
        ),
      ],
    );
    _checkFileStatus();
  }

  void _checkFileStatus() {
    setState(() {
      _fileExists = File(_filePath).existsSync();
    });
  }

  Future<void> _saveToFile() async {
    try {
      await _storage.save(_presentation, _filePath);
      _checkFileStatus();
      setState(() {
        _statusMessage = 'Presentation saved to $_filePath';
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Saved presentation to file!')),
        );
      }
    } catch (e) {
      setState(() {
        _statusMessage = 'Error saving file: $e';
      });
    }
  }

  Future<void> _loadFromFile() async {
    try {
      final file = File(_filePath);
      if (!await file.exists()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('File does not exist on disk!')),
          );
        }
        return;
      }
      final loaded = await _storage.load(file);
      if (loaded != null) {
        setState(() {
          _presentation = loaded;
          _selectedSlideIndex = 0;
          _statusMessage = 'Loaded presentation from $_filePath';
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Loaded presentation from file!')),
          );
        }
      }
    } catch (e) {
      setState(() {
        _statusMessage = 'Error loading file: $e';
      });
    }
  }

  Future<void> _deleteFile() async {
    try {
      final deleted = await _storage.deleteFile(_filePath);
      _checkFileStatus();
      setState(() {
        _statusMessage = deleted ? 'File deleted from disk' : 'File did not exist';
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              deleted ? 'File deleted successfully!' : 'File does not exist.',
            ),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _statusMessage = 'Error deleting file: $e';
      });
    }
  }

  void _addSlide() {
    setState(() {
      final slideCount = _presentation.slides.length + 1;
      final newSlide = Slide(
        id: 'slide_${DateTime.now().millisecondsSinceEpoch}',
        title: 'Slide $slideCount',
        elements: [],
      );
      _presentation.addSlide(newSlide);
      _selectedSlideIndex = _presentation.slides.length - 1;
      _statusMessage = 'Added Slide $slideCount';
    });
  }

  void _deleteSlide(int index) {
    if (_presentation.slides.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot delete the only slide')),
      );
      return;
    }
    setState(() {
      final deletedTitle = _presentation.slides[index].title;
      _presentation.removeSlide(_presentation.slides[index].id);
      if (_selectedSlideIndex >= _presentation.slides.length) {
        _selectedSlideIndex = _presentation.slides.length - 1;
      }
      _statusMessage = 'Deleted $deletedTitle';
    });
  }

  void _addTextElement(Slide currentSlide) {
    setState(() {
      final newEl = TextElement(
        id: 'el_text_${DateTime.now().millisecondsSinceEpoch}',
        text: 'New Text Element',
        fontSize: 18,
      );
      currentSlide.addElement(newEl);
      _statusMessage = 'Created Text Element';
    });
  }

  void _addImageElement(Slide currentSlide) {
    setState(() {
      final newEl = ImageElement(
        id: 'el_img_${DateTime.now().millisecondsSinceEpoch}',
        imageUrl: 'https://picsum.photos/200/120',
      );
      currentSlide.addElement(newEl);
      _statusMessage = 'Created Image Element';
    });
  }

  void _addShapeElement(Slide currentSlide) {
    setState(() {
      final newEl = ShapeElement(
        id: 'el_shape_${DateTime.now().millisecondsSinceEpoch}',
        shapeType: 'Rectangle',
      );
      currentSlide.addElement(newEl);
      _statusMessage = 'Created Shape Element';
    });
  }

  void _deleteElement(Slide currentSlide, String elementId) {
    setState(() {
      currentSlide.removeElement(elementId);
      _statusMessage = 'Deleted element ($elementId)';
    });
  }

  void _editTextElement(Slide slide, TextElement element) {
    final textController = TextEditingController(text: element.text);
    double fontSize = element.fontSize.toDouble();

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Edit Text Element'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: textController,
                    decoration: const InputDecoration(
                      labelText: 'Text Content',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Font Size: ${fontSize.round()}'),
                  Slider(
                    value: fontSize,
                    min: 10,
                    max: 48,
                    divisions: 38,
                    onChanged: (val) {
                      setDialogState(() {
                        fontSize = val;
                      });
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      slide.updateElement(
                        element.copyWith(
                          text: textController.text,
                          fontSize: fontSize.round(),
                        ),
                      );
                      _statusMessage = 'Updated Text Element';
                    });
                    Navigator.pop(context);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _editImageElement(Slide slide, ImageElement element) {
    final urlController = TextEditingController(text: element.imageUrl);
    final sampleUrls = [
      'https://picsum.photos/200/120',
      'https://picsum.photos/300/200',
      'https://picsum.photos/150/150',
    ];

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Edit Image Element'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: urlController,
                decoration: const InputDecoration(
                  labelText: 'Image URL',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              const Text('Preset Images:'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: sampleUrls.map((url) {
                  return ActionChip(
                    label: Text(url.split('/').last),
                    onPressed: () {
                      urlController.text = url;
                    },
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  slide.updateElement(
                    element.copyWith(imageUrl: urlController.text),
                  );
                  _statusMessage = 'Updated Image Element';
                });
                Navigator.pop(context);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  void _editShapeElement(Slide slide, ShapeElement element) {
    String selectedShape = element.shapeType;
    final shapes = ['Rectangle', 'Circle', 'Triangle', 'Star'];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Edit Shape Element'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Select Shape Type:'),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: shapes.map((shape) {
                      final isSelected = selectedShape == shape;
                      return ChoiceChip(
                        label: Text(shape),
                        selected: isSelected,
                        onSelected: (selected) {
                          if (selected) {
                            setDialogState(() {
                              selectedShape = shape;
                            });
                          }
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      slide.updateElement(
                        element.copyWith(shapeType: selectedShape),
                      );
                      _statusMessage = 'Updated Shape Element';
                    });
                    Navigator.pop(context);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildShapeWidget(String shapeType) {
    switch (shapeType.toLowerCase()) {
      case 'circle':
        return Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: Colors.blueAccent,
            shape: BoxShape.circle,
          ),
        );
      case 'triangle':
        return const Icon(Icons.change_history, size: 40, color: Colors.green);
      case 'star':
        return const Icon(Icons.star, size: 40, color: Colors.amber);
      case 'rectangle':
      default:
        return Container(
          width: 50,
          height: 30,
          color: Colors.deepOrangeAccent,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentSlide = _presentation.slides.isNotEmpty
        ? _presentation.slides[_selectedSlideIndex.clamp(0, _presentation.slides.length - 1)]
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(_presentation.title),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.folder, color: Colors.amber),
                        const SizedBox(width: 8),
                        const Text(
                          'File Storage Controls',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const Spacer(),
                        Chip(
                          avatar: Icon(
                            _fileExists ? Icons.check_circle : Icons.cancel,
                            color: _fileExists ? Colors.green : Colors.red,
                            size: 18,
                          ),
                          label: Text(_fileExists ? 'File Exists' : 'No File'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'File Path: $_filePath',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    Text(
                      'Status: $_statusMessage',
                      style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _saveToFile,
                          icon: const Icon(Icons.save),
                          label: const Text('Save to File'),
                        ),
                        ElevatedButton.icon(
                          onPressed: _loadFromFile,
                          icon: const Icon(Icons.folder_open),
                          label: const Text('Load from File'),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red.shade800,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _deleteFile,
                          icon: const Icon(Icons.delete_forever),
                          label: const Text('Delete File'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Slides',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        ElevatedButton.icon(
                          onPressed: _addSlide,
                          icon: const Icon(Icons.add),
                          label: const Text('Add Slide'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: List.generate(_presentation.slides.length, (index) {
                          final isSelected = index == _selectedSlideIndex;
                          final slide = _presentation.slides[index];
                          return Container(
                            margin: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              selected: isSelected,
                              label: Text('${slide.title} (${slide.elements.length})'),
                              onSelected: (_) {
                                setState(() {
                                  _selectedSlideIndex = index;
                                });
                              },
                              onDeleted: _presentation.slides.length > 1
                                  ? () => _deleteSlide(index)
                                  : null,
                              deleteIcon: const Icon(Icons.close, size: 16),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (currentSlide != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Current Slide: ${currentSlide.title}',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Elements Count: ${currentSlide.elements.length}',
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _addTextElement(currentSlide),
                            icon: const Icon(Icons.text_fields),
                            label: const Text('+ Text'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _addImageElement(currentSlide),
                            icon: const Icon(Icons.image),
                            label: const Text('+ Image'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _addShapeElement(currentSlide),
                            icon: const Icon(Icons.category),
                            label: const Text('+ Shape'),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      if (currentSlide.elements.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24.0),
                          child: Center(
                            child: Text(
                              'No elements in this slide. Use the buttons above to add elements!',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: currentSlide.elements.length,
                          separatorBuilder: (context, index) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final element = currentSlide.elements[index];
                            return _buildElementCard(currentSlide, element);
                          },
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildElementCard(Slide slide, Element element) {
    if (element is TextElement) {
      return Card(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: ListTile(
          leading: const CircleAvatar(
            child: Icon(Icons.text_fields),
          ),
          title: Text(
            element.text,
            style: TextStyle(fontSize: element.fontSize.toDouble()),
          ),
          subtitle: Text('Type: Text | Font Size: ${element.fontSize} | ID: ${element.id}'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.edit, color: Colors.blue),
                onPressed: () => _editTextElement(slide, element),
              ),
              IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () => _deleteElement(slide, element.id),
              ),
            ],
          ),
        ),
      );
    } else if (element is ImageElement) {
      return Card(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: ListTile(
          leading: SizedBox(
            width: 40,
            height: 40,
            child: Image.network(
              element.imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  color: Colors.grey,
                  child: const Icon(Icons.broken_image, size: 24),
                );
              },
            ),
          ),
          title: Text(
            element.imageUrl,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text('Type: Image | ID: ${element.id}'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.edit, color: Colors.blue),
                onPressed: () => _editImageElement(slide, element),
              ),
              IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () => _deleteElement(slide, element.id),
              ),
            ],
          ),
        ),
      );
    } else if (element is ShapeElement) {
      return Card(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: ListTile(
          leading: SizedBox(
            width: 40,
            height: 40,
            child: Center(child: _buildShapeWidget(element.shapeType)),
          ),
          title: Text('Shape: ${element.shapeType}'),
          subtitle: Text('Type: Shape | ID: ${element.id}'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.edit, color: Colors.blue),
                onPressed: () => _editShapeElement(slide, element),
              ),
              IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () => _deleteElement(slide, element.id),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: ListTile(
        title: Text('Unknown Element: ${element.id}'),
        trailing: IconButton(
          icon: const Icon(Icons.delete, color: Colors.red),
          onPressed: () => _deleteElement(slide, element.id),
        ),
      ),
    );
  }
}
