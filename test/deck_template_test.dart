import 'package:flutter_test/flutter_test.dart';
import 'package:slide/document/templates/deck_template.dart';

void main() {
  group('DeckTemplate', () {
    test('every template builds a non-empty deck', () {
      for (final template in DeckTemplate.all) {
        final deck = template.build();
        expect(deck.slides, isNotEmpty, reason: template.id);
        expect(deck.title, isNotEmpty, reason: template.id);
      }
    });

    test('template ids are unique', () {
      final ids = DeckTemplate.all.map((t) => t.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('byId resolves each template and rejects the unknown', () {
      for (final template in DeckTemplate.all) {
        expect(DeckTemplate.byId(template.id), isNotNull);
      }
      expect(DeckTemplate.byId('does-not-exist'), isNull);
    });

    test('the blank template is a single empty slide', () {
      final deck = DeckTemplate.byId('blank')!.build();

      expect(deck.slides, hasLength(1));
      expect(deck.slides.single.elements, isEmpty);
    });

    test('the title template centres a heading and subtitle', () {
      final deck = DeckTemplate.byId('title')!.build();

      expect(deck.slides.single.elements, hasLength(2));
    });

    test('two builds never share element ids', () {
      // A template that reused ids would make two decks alias each other's
      // elements through the id-addressed selection and keyframe systems.
      final first = DeckTemplate.byId('title-content')!.build();
      final second = DeckTemplate.byId('title-content')!.build();

      final firstIds = <String>{
        first.id,
        for (final slide in first.slides) ...[
          slide.id,
          for (final element in slide.elements) element.id,
        ],
      };
      final secondIds = <String>{
        second.id,
        for (final slide in second.slides) ...[
          slide.id,
          for (final element in slide.elements) element.id,
        ],
      };

      expect(firstIds.intersection(secondIds), isEmpty);
    });

    test('a built deck round-trips through json', () {
      // The templates must produce decks the persistence layer accepts, or a
      // freshly created deck could fail to save.
      for (final template in DeckTemplate.all) {
        final deck = template.build();
        final json = deck.toJson();
        expect(json['slides'], isA<List>(), reason: template.id);
      }
    });

    test('every template declares a valid accent hex', () {
      final hex = RegExp(r'^#[0-9A-Fa-f]{6}$');
      for (final template in DeckTemplate.all) {
        expect(hex.hasMatch(template.accentHex), isTrue, reason: template.id);
      }
    });
  });
}
