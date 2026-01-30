import 'dart:typed_data';

import 'package:slide/document/models/element.dart';

class Slide {
  final String id;
  final String title;
  final List<Element> elements;
  Uint8List? thumbnailBytes;
  String backgroundColorHex;

  Slide({
    required this.id,
    required this.title,
    required this.elements,
    this.thumbnailBytes,
    this.backgroundColorHex = '#FFFFFF',
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'backgroundColorHex': backgroundColorHex,
      'elements': elements.map((e) => e.toJson()).toList(),
    };
  }

  factory Slide.fromJson(Map<String, dynamic> json) {
    return Slide(
      id: json['id'],
      title: json['title'],
      backgroundColorHex: json['backgroundColorHex'] ?? '#FFFFFF',
      elements: (json['elements'] as List)
          .map((elementJson) => Element.fromJson(elementJson))
          .toList(),
    );
  }

  // Methods

  void addElement(Element element) {
    elements.add(element);
  }

  void removeElement(String elementId) {
    elements.removeWhere((element) => element.id == elementId);
  }

  void updateElement(Element newElement) {
    final index = elements.indexWhere((e) => e.id == newElement.id);
    if (index != -1) {
      elements[index] = newElement;
    }
  }

  void bringToFront(String elementId) {
    final index = elements.indexWhere((e) => e.id == elementId);
    if (index != -1 && index < elements.length - 1) {
      final element = elements.removeAt(index);
      elements.add(element);
    }
  }

  void sendToBack(String elementId) {
    final index = elements.indexWhere((e) => e.id == elementId);
    if (index > 0) {
      final element = elements.removeAt(index);
      elements.insert(0, element);
    }
  }

  void bringForward(String elementId) {
    final index = elements.indexWhere((e) => e.id == elementId);
    if (index != -1 && index < elements.length - 1) {
      final element = elements.removeAt(index);
      elements.insert(index + 1, element);
    }
  }

  void sendBackward(String elementId) {
    final index = elements.indexWhere((e) => e.id == elementId);
    if (index > 0) {
      final element = elements.removeAt(index);
      elements.insert(index - 1, element);
    }
  }
}
