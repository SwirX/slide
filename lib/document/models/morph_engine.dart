import 'dart:ui' show lerpDouble;

import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/slide.dart';

/// A matched pair of elements across two consecutive slides that will be
/// interpolated instead of crossfaded.
class MorphPair {
  final Element from;
  final Element to;

  const MorphPair(this.from, this.to);
}

/// Computes morph pairs between consecutive slides.
///
/// Matching rule: same element id, unless the outgoing slide declares a
/// manual [Slide.morphLinks] override for it.
class MorphEngine {
  /// Returns pairs plus the unmatched elements of each side.
  static ({List<MorphPair> pairs, List<Element> onlyFrom, List<Element> onlyTo})
      pair(Slide from, Slide to) {
    final toById = {for (final e in to.elements) e.id: e};
    final consumed = <String>{};
    final pairs = <MorphPair>[];
    final onlyFrom = <Element>[];

    for (final e in from.elements) {
      final manualTarget = from.morphLinks[e.id];
      final matchId = manualTarget ?? e.id;
      final other = toById[matchId];
      if (other != null && !consumed.contains(matchId)) {
        consumed.add(matchId);
        pairs.add(MorphPair(e, other));
      } else {
        onlyFrom.add(e);
      }
    }
    final onlyTo =
        to.elements.where((e) => !consumed.contains(e.id)).toList();
    return (pairs: pairs, onlyFrom: onlyFrom, onlyTo: onlyTo);
  }

  /// Element box [x, y, w, h] lerped at progress [t].
  static List<double> lerpBox(List<double> a, List<double> b, double t) => [
        lerpDouble(a[0], b[0], t)!,
        lerpDouble(a[1], b[1], t)!,
        lerpDouble(a[2], b[2], t)!,
        lerpDouble(a[3], b[3], t)!,
      ];

  static double lerpRotation(double a, double b, double t) =>
      lerpDouble(a, b, t) ?? 0;
}
