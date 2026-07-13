import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/element_copy.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/keyframe.dart';
import 'package:slide/document/models/slide.dart';

/// Cross-presentation clipboard.
///
/// Selections are serialized (elements + their animations, or whole slides)
/// behind a marker prefix and pushed through the SYSTEM clipboard, so a copy
/// survives closing the app, opening another deck or running two windows.
class DeckClipboard {
  static const String marker = 'SLIDE/1 ';

  // ------------------------------------------------------------------ write

  Future<void> putElements(
      List<Element> elements, List<ElementAnimation> animations) async {
    await Clipboard.setData(ClipboardData(text: marker + jsonEncode({
          'kind': 'elements',
          'elements': [for (final e in elements) e.toJson()],
          'animations': [for (final a in animations) a.toJson()],
        })));
  }

  Future<void> putSlides(List<Slide> slides) async {
    await Clipboard.setData(ClipboardData(text: marker + jsonEncode({
          'kind': 'slides',
          'slides': [for (final s in slides) s.toJson()],
        })));
  }

  // ------------------------------------------------------------------- read

  Future<DeckClipboardPayload?> read() async {
    final text = (await Clipboard.getData('text/plain'))?.text;
    if (text == null || !text.startsWith(marker)) return null;
    return parsePayload(text.substring(marker.length));
  }

  /// Pure parser so tests can run without platform channels.
  static DeckClipboardPayload? parsePayload(String raw) {
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      switch (json['kind']) {
        case 'elements':
          final elements = ((json['elements'] as List?) ?? [])
              .map((e) =>
                  Element.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
          if (elements.isEmpty) return null;
          final animations = ((json['animations'] as List?) ?? [])
              .map((a) => ElementAnimation.fromJson(
                  Map<String, dynamic>.from(a as Map)))
              .toList();
          return DeckClipboardPayload.elements(elements, animations);
        case 'slides':
          final slides = ((json['slides'] as List?) ?? [])
              .map((s) =>
                  Slide.fromJson(Map<String, dynamic>.from(s as Map)))
              .toList();
          if (slides.isEmpty) return null;
          return DeckClipboardPayload.slides(slides);
        default:
          return null;
      }
    } catch (_) {
      return null;
    }
  }

  // ----------------------------------------------------------- instantiation

  /// Deep-copies payload elements with FRESH ids (recursively through groups)
  /// and rewrites animation targets to match. [offset] nudges the pasted box
  /// so copies never sit perfectly on top of the source.
  static (List<Element>, List<ElementAnimation>, Map<String, String>)
      instantiateElements(DeckClipboardPayload payload,
          {double offset = 24}) {
    final idMap = <String, String>{};
    final copied = [
      for (final e in payload.elements!) _regenElement(e, idMap, offset: offset),
    ];
    final anims = [
      for (final a in payload.animations!)
        if (idMap.containsKey(a.targetElementId)) _remapAnimation(a, idMap),
    ];
    return (copied, anims, idMap);
  }

  /// Deep-copies payload slides with fresh ids everywhere; morph links are
  /// remapped through the same table so pairs survive the trip.
  static List<Slide> instantiateSlides(DeckClipboardPayload payload) {
    return [
      for (final slide in payload.slides!)
        () {
          final idMap = <String, String>{};
          final elements =
              slide.elements.map((e) => _regenElement(e, idMap)).toList();
          final anims = slide.animations
              .where((a) => idMap.containsKey(a.targetElementId))
              .map(_remapAnimationWith(idMap))
              .toList();
          return Slide(
            id: 'slide_${DateTime.now().microsecondsSinceEpoch}_'
                '${idMap.length}',
            title: slide.title,
            elements: elements,
            backgroundColorHex: slide.backgroundColorHex,
            animations: anims,
            morphTransition: slide.morphTransition,
            morphDurationMs: slide.morphDurationMs,
            morphLinks: {
              for (final entry in slide.morphLinks.entries)
                if (idMap.containsKey(entry.key) &&
                    idMap.containsKey(entry.value))
                  idMap[entry.key]!: idMap[entry.value]!,
            },
            thumbnailBytes: null,
          );
        }(),
    ];
  }

  static Element _regenElement(Element element, Map<String, String> idMap,
      {double offset = 0}) {
    final newId = 'el_${DateTime.now().microsecondsSinceEpoch}_'
        '${idMap.length}_${element.id.hashCode.abs() % 99991}';
    idMap[element.id] = newId;

    Element fresh;
    if (element is GroupElement) {
      final children = [
        for (final child in element.elements)
          _regenElement(child, idMap),
      ];
      fresh = GroupElement(
        id: newId,
        elements: children,
        boundingBox: _shifted(element.boundingBox, offset),
        rotation: element.rotation,
        cornerRadius: element.cornerRadius,
        opacity: element.opacity,
        fillColorHex: element.fillColorHex,
        strokeColorHex: element.strokeColorHex,
        strokeWidth: element.strokeWidth,
        name: element.name,
        anchorX: element.anchorX,
        anchorY: element.anchorY,
      );
      return fresh;
    }

    fresh = element.copyWithId(newId);
    if (offset != 0 && element.boundingBox.length >= 4) {
      fresh = fresh.copyWithBox(_shifted(element.boundingBox, offset));
    }
    return fresh;
  }

  static List<double> _shifted(List<double> box, double offset) => [
        box[0] + offset,
        box[1] + offset,
        box[2],
        box[3],
      ];

  static ElementAnimation _remapAnimation(
          ElementAnimation anim, Map<String, String> idMap) =>
      _remapAnimationWith(idMap)(anim);

  static ElementAnimation Function(ElementAnimation) _remapAnimationWith(
      Map<String, String> idMap) {
    return (anim) {
      final target = idMap[anim.targetElementId];
      return ElementAnimation(
        id: 'anim_${DateTime.now().microsecondsSinceEpoch}_${anim.id.hashCode.abs() % 99991}',
        targetElementId: target ?? anim.targetElementId,
        trigger: anim.trigger,
        delayMs: anim.delayMs,
        durationMs: anim.durationMs,
        tracks: [
          for (final t in anim.tracks)
            AnimationTrack(
              property: t.property,
              keyframes: [...t.keyframes],
            ),
        ],
      );
    };
  }
}

/// What a clipboard read produced.
class DeckClipboardPayload {
  final List<Element>? elements;
  final List<ElementAnimation>? animations;
  final List<Slide>? slides;

  const DeckClipboardPayload._(this.elements, this.animations, this.slides);

  factory DeckClipboardPayload.elements(
          List<Element> elements, List<ElementAnimation> animations) =>
      DeckClipboardPayload._(elements, animations, null);

  factory DeckClipboardPayload.slides(List<Slide> slides) =>
      DeckClipboardPayload._(null, null, slides);

  bool get isElements => elements != null;
  bool get isSlides => slides != null;
}
