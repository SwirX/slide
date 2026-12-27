import 'dart:typed_data';

import 'package:slide/document/models/deck/placeholder_type.dart';
import 'package:slide/document/models/deck/transition_field.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/element_animation.dart';

class Slide {
  final String id;
  final String title;
  final List<Element> elements;
  Uint8List? thumbnailBytes;
  String backgroundColorHex;

  /// Speaker notes: shown in the presenter view, never on the stage.
  String notes;

  /// Ordered element animations played when the slide shows.
  final List<ElementAnimation> animations;

  /// Morph transition toggle: same-id elements lerp to their next-slide
  /// counterparts instead of hard cutting.
  bool morphTransition;
  int morphDurationMs;

  /// Manual overrides for morph pairing: element id on THIS slide maps to the
  /// id it should morph toward on the NEXT slide.
  final Map<String, String> morphLinks;

  /// Outgoing transition. [morphTransition] still wins when set, so no existing
  /// deck changes behaviour.
  TransitionField transition;

  /// Element id to the placeholder slot it filled on import, so export can
  /// re-emit `p:ph` and layout-aware editing knows which box is the title.
  final Map<String, PlaceholderType> placeholderMap;

  Slide({
    required this.id,
    required this.title,
    required this.elements,
    this.thumbnailBytes,
    this.backgroundColorHex = '#FFFFFF',
    this.notes = '',
    List<ElementAnimation>? animations,
    this.morphTransition = false,
    this.morphDurationMs = 450,
    Map<String, String>? morphLinks,
    this.transition = const TransitionField(),
    Map<String, PlaceholderType>? placeholderMap,
  })  : animations = animations ?? [],
        morphLinks = morphLinks ?? {},
        placeholderMap = placeholderMap ?? {};

  /// Transition actually played, resolving the legacy morph flag's precedence.
  TransitionField get effectiveTransition => morphTransition
      ? TransitionField(
          type: TransitionType.morph,
          durationMs: morphDurationMs,
        )
      : transition;

  PlaceholderType? placeholderFor(String elementId) =>
      placeholderMap[elementId];

  /// Returns a copy with the supplied fields replaced.
  ///
  /// Keeps slide identity stable while one field changes, which matters for
  /// the importer's fidelity diffs and the editor's rebuild boundaries.
  Slide copyWith({
    String? id,
    String? title,
    List<Element>? elements,
    Uint8List? thumbnailBytes,
    String? backgroundColorHex,
    String? notes,
    List<ElementAnimation>? animations,
    bool? morphTransition,
    int? morphDurationMs,
    Map<String, String>? morphLinks,
    TransitionField? transition,
    Map<String, PlaceholderType>? placeholderMap,
  }) =>
      Slide(
        id: id ?? this.id,
        title: title ?? this.title,
        elements: elements ?? this.elements,
        thumbnailBytes: thumbnailBytes ?? this.thumbnailBytes,
        backgroundColorHex: backgroundColorHex ?? this.backgroundColorHex,
        notes: notes ?? this.notes,
        animations: animations ?? this.animations,
        morphTransition: morphTransition ?? this.morphTransition,
        morphDurationMs: morphDurationMs ?? this.morphDurationMs,
        morphLinks: morphLinks ?? this.morphLinks,
        transition: transition ?? this.transition,
        placeholderMap: placeholderMap ?? this.placeholderMap,
      );

  Element? elementForPlaceholder(PlaceholderType type) {
    for (final entry in placeholderMap.entries) {
      if (entry.value != type) continue;
      for (final element in elements) {
        if (element.id == entry.key) return element;
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'backgroundColorHex': backgroundColorHex,
      'notes': notes,
      'elements': elements.map((e) => e.toJson()).toList(),
      'animations': animations.map((a) => a.toJson()).toList(),
      'morphTransition': morphTransition,
      'morphDurationMs': morphDurationMs,
      'morphLinks': morphLinks,
      if (!transition.isNone) 'transition': transition.toJson(),
      if (placeholderMap.isNotEmpty)
        'phMap': {
          for (final entry in placeholderMap.entries)
            entry.key: entry.value.name,
        },
    };
  }

  factory Slide.fromJson(Map<String, dynamic> json) {
    final rawPlaceholders = json['phMap'];
    return Slide(
      id: json['id'],
      title: json['title'],
      backgroundColorHex: json['backgroundColorHex'] ?? '#FFFFFF',
      notes: json['notes'] as String? ?? '',
      animations: ((json['animations'] as List?) ?? [])
          .map((a) =>
              ElementAnimation.fromJson(Map<String, dynamic>.from(a)))
          .toList(),
      morphTransition: json['morphTransition'] as bool? ?? false,
      morphLinks: ((json['morphLinks'] as Map?) ?? {})
          .map((k, v) => MapEntry(k as String, v as String)),
      morphDurationMs:
          (json['morphDurationMs'] as num?)?.toInt() ?? 450,
      elements: (json['elements'] as List)
          .map((elementJson) => Element.fromJson(elementJson))
          .toList(),
      transition: json['transition'] is Map
          ? TransitionField.fromJson(
              Map<String, dynamic>.from(json['transition'] as Map))
          : const TransitionField(),
      placeholderMap: rawPlaceholders is Map
          ? {
              for (final entry in rawPlaceholders.entries)
                if (PlaceholderType.fromName(entry.value?.toString()) != null)
                  entry.key.toString():
                      PlaceholderType.fromName(entry.value.toString())!,
            }
          : null,
    );
  }

  // Methods

  void addElement(Element element) {
    elements.add(element);
  }

  void removeElement(String elementId) {
    elements.removeWhere((element) => element.id == elementId);
    placeholderMap.remove(elementId);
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
