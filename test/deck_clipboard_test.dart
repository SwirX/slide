import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:slide/core/services/deck_clipboard.dart';
import 'package:slide/document/models/element_animation.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/keyframe.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DeckClipboard.parsePayload', () {
    test('round-trips elements with animations', () {
      final payload = DeckClipboardPayload.elements(
        [
          TextElement.plain(id: 'a', text: 'hi'),
          GroupElement(
            id: 'g',
            elements: [ShapeElement(id: 'c', shapeType: 'circle')],
          ),
        ],
        [
          ElementAnimation(
            id: 'anim',
            targetElementId: 'a',
            tracks: [
              AnimationTrack(property: 'opacity', keyframes: [
                Keyframe(timeMs: 0, value: 0),
              ]),
            ],
          ),
        ],
      );

      // Encode the same way putElements would.
      final raw = '{"kind":"elements","elements":['
          '${payload.elements!.map((e) => _enc(e.toJson())).join(',')}'
          '],"animations":['
          '${payload.animations!.map((a) => _enc(a.toJson())).join(',')}'
          ']}';
      final parsed = DeckClipboard.parsePayload(raw);
      expect(parsed, isNotNull);
      expect(parsed!.isElements, isTrue);
      expect(parsed.elements!.length, 2);
      expect(parsed.animations, hasLength(1));
    });

    test('rejects foreign payloads', () {
      expect(DeckClipboard.parsePayload('{"kind":"other"}'), isNull);
      expect(DeckClipboard.parsePayload('not json'), isNull);
      expect(
        DeckClipboard.parsePayload('{"kind":"elements","elements":[]}'),
        isNull,
      );
    });
  });

  group('instantiateElements', () {
    test('regenerates ids recursively and remaps animation targets', () {
      final group = GroupElement(
        id: 'g1',
        elements: [
          TextElement.plain(id: 't1', text: 'a'),
          TextElement.plain(id: 't2', text: 'b'),
        ],
      );
      final anim = ElementAnimation(id: 'x1', targetElementId: 't1');
      final (elements, anims, idMap) =
          DeckClipboard.instantiateElements(
              DeckClipboardPayload.elements([group], [anim]));

      expect(idMap['g1'], isNot('g1'));
      expect(elements.first.id, idMap['g1']);
      final pastedGroup = elements.first as GroupElement;
      expect(pastedGroup.elements[0].id, idMap['t1']);
      expect(pastedGroup.elements[1].id, idMap['t2']);
      expect(anims.single.targetElementId, idMap['t1']);
      expect(anims.single.id, isNot('x1'));
    });

    test('pastes are offset from the source box', () {
      final (elements, _, _) = DeckClipboard.instantiateElements(
        DeckClipboardPayload.elements([
          TextElement.plain(id: 'a', text: '', boundingBox: [100, 100, 50, 50]),
        ], []),
      );
      expect(elements.first.boundingBox[0], closeTo(124, 0.01));
    });
  });

  group('instantiateSlides', () {
    test('fresh slide + element ids, morph links remapped', () {
      final slide = Slide(
        id: 's1',
        title: 'T',
        elements: [TextElement.plain(id: 'e1', text: 'x')],
        morphLinks: {'e1': 'e1'},
      );
      final slides = DeckClipboard.instantiateSlides(
          DeckClipboardPayload.slides([slide]));
      final copy = slides.single;
      expect(copy.id, isNot('s1'));
      expect(copy.elements.single.id, isNot('e1'));
      expect(copy.morphLinks.values.single, copy.elements.single.id);
      expect(copy.thumbnailBytes, isNull);
    });
  });
}

/// jsonEncode of an already-encoded string keeps it a valid JSON literal.
String _enc(Map<String, dynamic> json) => jsonEncode(json);
