import 'package:slide/document/models/element.dart';

class Slide {
  final String id;
  final String title;
  final List<Element> elements;

  Slide({required this.id, required this.title, required this.elements});

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'elements': elements.map((e) => e.toJson()).toList(),
    };
  }

  factory Slide.fromJson(Map<String, dynamic> json) {
    return Slide(
      id: json['id'],
      title: json['title'],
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
}
