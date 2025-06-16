import 'package:flutter/material.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  Presentation? _presentation;

  @override
  void initState() {
    super.initState();
    _presentation = Presentation(id: '1', title: 'My Presentation', slides: []);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Editor Page')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Editor Page'),
            SizedBox(height: 20),
            // Placeholder for testing the presentation and slides functions
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  onPressed: () {
                    // Add a new slide to the presentation
                    setState(() {
                      _presentation?.addSlide(
                        Slide(
                          id: DateTime.now().toString(),
                          title: 'New Slide',
                          elements: [],
                        ),
                      );
                    });
                  },
                  child: const Text('New Slide'),
                ),
                SizedBox(width: 20),
                ElevatedButton(
                  onPressed: () {
                    // Remove the last slide from the presentation
                    if (_presentation?.slides.isNotEmpty == true) {
                      _presentation?.removeSlide(_presentation!.slides.last.id);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('No slides to remove')),
                      );
                    }
                  },
                  child: const Text('Remove Slide'),
                ),
              ],
            ),
            ..._presentation?.slides
                    .map(
                      (slide) => Card(
                        child: ListTile(
                          title: Text(slide.title),
                          subtitle: Text(slide.id),
                          // buttons to add/remove elements can be added here for testing
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.add),
                                onPressed: () {
                                  // Add a new element to the slide
                                  setState(() {
                                    slide.addElement(
                                      TextElement(
                                        id: DateTime.now().toString(),
                                        text: 'New Element',
                                      ),
                                    );
                                  });
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.remove),
                                onPressed: () {
                                  // Remove the last element from the slide
                                  if (slide.elements.isNotEmpty) {
                                    setState(() {
                                      slide.removeElement(
                                        slide.elements.last.id,
                                      );
                                    });
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList() ??
                [],
          ],
        ),
      ),
    );
  }
}
