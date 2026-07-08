import 'dart:typed_data';

import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/element_animation.dart';

class Slide {
  final String id;
  final String title;
  final List<Element> elements;
  Uint8List? thumbnailBytes;
  String backgroundColorHex;

  /// Ordered element animations played when the slide shows.
  final List<ElementAnimation> animations;

  /// Morph transition toggle: same-id elements lerp to their next-slide
  /// counterparts instead of hard cutting.
  bool morphTransition;
  int morphDurationMs;

  Slide({
    required this.id,
    required this.title,
    required this.elements,
    this.thumbnailBytes,
    this.backgroundColorHex = '#FFFFFF',
    List<ElementAnimation>? animations,
    this.morphTransition = false,
    this.morphDurationMs = 450,
  }) : animations = animations ?? [];

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'backgroundColorHex': backgroundColorHex,
      'elements': elements.map((e) => e.toJson()).toList(),
      'animations': animations.map((a) => a.toJson()).toList(),
      'morphTransition': morphTransition,
      'morphDurationMs': morphDurationMs,
    };
  }

  factory Slide.fromJson(Map<String, dynamic> json) {
    return Slide(
      id: json['id'],
      title: json['title'],
      backgroundColorHex: json['backgroundColorHex'] ?? '#FFFFFF',
      animations: ((json['animations'] as List?) ?? [])
          .map((a) =>
              ElementAnimation.fromJson(Map<String, dynamic>.from(a)))
          .toList(),
      morphTransition: json['morphTransition'] as bool? ?? false,
      morphDurationMs:
          (json['morphDurationMs'] as num?)?.toInt() ?? 450,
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
