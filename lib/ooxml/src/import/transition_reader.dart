import 'package:slide/document/models/deck/transition_field.dart';
import 'package:slide/ooxml/src/import/import_result.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';
import 'package:xml/xml.dart';

/// Maps a slide's `p:transition` to the model's transition field.
///
/// The transition element wraps a single child naming the effect (`p:fade`,
/// `p:push`, `p14:morph`). Effects outside the model's seven collapse to a fade
/// of the same duration, recorded as degraded, so a deck never loses its timing
/// even when the exact effect is not reproduced.
class TransitionReader {
  const TransitionReader();

  TransitionField read(
    XmlElement? transition, {
    required ImportReport report,
  }) {
    if (transition == null) return const TransitionField();

    // dur is milliseconds; PowerPoint sometimes omits it.
    final durationMs = int.tryParse(transition.attr('dur') ?? '') ??
        TransitionField.defaultDurationMs;

    // The first child element names the effect.
    final effect = transition.childElements.firstOrNull;
    if (effect == null) {
      return TransitionField(durationMs: durationMs);
    }

    final type = TransitionType.fromOoxmlTagName(effect.name.local);
    final direction = _direction(effect);

    if (type == TransitionType.none && effect.name.local != 'none') {
      report.degraded(
        'transition.unsupported',
        'transition "${effect.name.local}" was mapped to a fade',
      );
      return TransitionField(
        type: TransitionType.fade,
        durationMs: durationMs,
      );
    }

    return TransitionField(
      type: type,
      direction: type.usesDirection ? direction : null,
      durationMs: durationMs,
    );
  }

  String? _direction(XmlElement effect) {
    final dir = effect.attr('dir');
    if (dir == null) return null;
    return TransitionField.directions.contains(dir) ? dir : null;
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final it = iterator;
    return it.moveNext() ? it.current : null;
  }
}
