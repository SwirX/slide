import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:slide/core/services/document_storage.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';

void main() {
  test('Presentation save, load, edit element, and delete file pipeline', () async {
    final storage = DocumentStorage();
    final tempFilePath = '${Directory.systemTemp.path}/test_presentation.json';

    // 1. Create presentation with elements
    final textEl = TextElement(id: 'text_1', text: 'Hello World', fontSize: 20);
    final imageEl = ImageElement(id: 'img_1', imageUrl: 'https://example.com/logo.png');
    final shapeEl = ShapeElement(id: 'shape_1', shapeType: 'rectangle');

    final slide = Slide(
      id: 'slide_1',
      title: 'Slide 1',
      elements: [textEl, imageEl, shapeEl],
    );

    final presentation = Presentation(
      id: 'pres_1',
      title: 'Test Presentation',
      slides: [slide],
    );

    // 2. Save presentation to file
    await storage.save(presentation, tempFilePath);
    final savedFile = File(tempFilePath);
    expect(await savedFile.exists(), isTrue);

    // 3. Load presentation from file
    final loaded = await storage.load(savedFile);
    expect(loaded, isNotNull);
    expect(loaded!.slides.length, equals(1));
    expect(loaded.slides.first.elements.length, equals(3));

    // 4. Edit elements using copyWith
    final updatedText = (loaded.slides.first.elements[0] as TextElement).copyWith(text: 'Updated Text');
    loaded.slides.first.updateElement(updatedText);
    expect((loaded.slides.first.elements[0] as TextElement).text, equals('Updated Text'));

    // 5. Delete element from slide
    loaded.slides.first.removeElement('img_1');
    expect(loaded.slides.first.elements.length, equals(2));

    // 6. Save modified presentation
    await storage.save(loaded, tempFilePath);
    final reloaded = await storage.load(savedFile);
    expect(reloaded!.slides.first.elements.length, equals(2));

    // 7. Delete saved file
    final deleted = await storage.deleteFile(tempFilePath);
    expect(deleted, isTrue);
    expect(await savedFile.exists(), isFalse);
  });
}
