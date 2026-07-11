import 'package:flutter_test/flutter_test.dart';
import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/morph_engine.dart';
import 'package:slide/document/models/slide.dart';

Element _el(String id, {List<double>? box}) => Element(
      id: id,
      type: ElementType.shape,
      boundingBox: box ?? [0, 0, 10, 10],
    );

Slide _slide(String id, List<Element> els, {Map<String, String>? links}) =>
    Slide(id: id, title: id, elements: els, morphLinks: links);

void main() {
  test('pairs elements sharing ids across slides', () {
    final a = _slide('s1', [_el('x'), _el('y')]);
    final b = _slide('s2', [_el('x'), _el('z')]);
    final r = MorphEngine.pair(a, b);
    expect(r.pairs.length, 1);
    expect(r.pairs.single.from.id, 'x');
    expect(r.onlyFrom.map((e) => e.id), ['y']);
    expect(r.onlyTo.map((e) => e.id), ['z']);
  });

  test('manual links reroute matching', () {
    final a = _slide('s1', [_el('old')], links: {'old': 'new'});
    final b = _slide('s2', [_el('new')]);
    final r = MorphEngine.pair(a, b);
    expect(r.pairs.length, 1);
    expect(r.pairs.single.to.id, 'new');
    expect(r.onlyFrom, isEmpty);
  });

  test('boxes interpolate linearly', () {
    expect(
      MorphEngine.lerpBox([0, 0, 10, 10], [20, 40, 30, 50], 0.5),
      [10, 20, 20, 30],
    );
  });
}
