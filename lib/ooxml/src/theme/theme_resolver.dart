import 'package:slide/document/models/deck/theme_slots.dart';
import 'package:slide/ooxml/src/package/pptx_package.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';
import 'package:slide/ooxml/src/theme/ooxml_color.dart';
import 'package:xml/xml.dart';

/// Resolves theme colour slots and font references, and turns any OOXML colour
/// container into a concrete hex value.
///
/// A colour in a slide rarely states its own RGB: it references a theme slot
/// (`schemeClr val="accent1"`) and applies transforms (`lumMod`, `shade`,
/// `tint`). Resolving that needs the deck's `clrScheme`, which is why every
/// reader that touches colour holds a [ThemeResolver].
class ThemeResolver {
  ThemeResolver._(this._colorScheme, this._fontScheme);

  /// Slot name to hex, e.g. `accent1` -> `#7C4DFF`.
  final Map<String, String> _colorScheme;
  final Map<String, String> _fontScheme;

  Map<String, String> get colorScheme => Map.unmodifiable(_colorScheme);
  Map<String, String> get fontScheme => Map.unmodifiable(_fontScheme);

  /// An empty resolver, for a deck with no theme part. Scheme lookups fall back
  /// to plausible defaults rather than failing.
  factory ThemeResolver.empty() => ThemeResolver._(const {}, const {});

  static ThemeResolver fromPart(PptxPackage package, String themePartName) {
    final document = package.readPartAsXml(themePartName);
    final elements = document.rootElement.childNamed('themeElements');
    if (elements == null) return ThemeResolver.empty();

    final colors = <String, String>{};
    final clrScheme = elements.childNamed('clrScheme');
    if (clrScheme != null) {
      for (final slot in clrScheme.childElements) {
        final hex = _resolveSchemeSlotColor(slot);
        if (hex != null) colors[slot.name.local] = hex;
      }
    }

    final fonts = <String, String>{};
    final fontScheme = elements.childNamed('fontScheme');
    if (fontScheme != null) {
      final major = fontScheme.childNamed('majorFont')?.childNamed('latin');
      final minor = fontScheme.childNamed('minorFont')?.childNamed('latin');
      final majorFace = major?.attr('typeface');
      final minorFace = minor?.attr('typeface');
      if (majorFace != null && majorFace.isNotEmpty) fonts['major'] = majorFace;
      if (minorFace != null && minorFace.isNotEmpty) fonts['minor'] = minorFace;
    }

    return ThemeResolver._(colors, fonts);
  }

  /// A scheme slot holds either an `srgbClr` or a `sysClr` (with a `lastClr`
  /// fallback). Both carry the raw hex directly, so no transform applies here.
  static String? _resolveSchemeSlotColor(XmlElement slot) {
    final srgb = slot.childNamed('srgbClr');
    if (srgb != null) {
      final val = srgb.attr('val');
      if (val != null) return '#${val.toUpperCase()}';
    }
    final sys = slot.childNamed('sysClr');
    if (sys != null) {
      final last = sys.attr('lastClr');
      if (last != null) return '#${last.toUpperCase()}';
    }
    return null;
  }

  /// The twelve model colour slots, with the two OOXML window-colour aliases
  /// mapped (`tx1`->`dk1`, `bg1`->`lt1`, `tx2`->`dk2`, `bg2`->`lt2`).
  ThemeSlots toThemeSlots() =>
      ThemeSlots(clrScheme: _modelSlots(), fontScheme: Map.of(_fontScheme));

  Map<String, String> _modelSlots() {
    final out = <String, String>{};
    for (final name in ThemeSlots.colorSlotNames) {
      final hex = _colorScheme[name];
      if (hex != null) out[name] = hex;
    }
    return out;
  }

  /// Hex for a scheme slot name, resolving window aliases and falling back to a
  /// readable default so a missing theme never yields an invisible element.
  String resolveSchemeColor(String slot) {
    final alias = _aliasSlot(slot);
    return _colorScheme[alias] ?? _defaultForSlot(alias);
  }

  /// Resolves any OOXML colour container (`solidFill`, `fgClr`, a gradient
  /// stop) to a hex string, applying every child transform in document order.
  ///
  /// Returns null when the container holds no recognised colour, so a caller
  /// can distinguish "no fill" from "black".
  String? resolveColorContainer(XmlElement container) {
    for (final child in container.childElements) {
      final base = _baseColor(child);
      if (base == null) continue;
      return _applyTransforms(base, child).toHex();
    }
    return null;
  }

  /// Resolves a colour child element (`srgbClr`, `schemeClr`, `sysClr`,
  /// `prstClr`, `scrgbClr`) to its untransformed base.
  OoxmlColor? _baseColor(XmlElement element) {
    switch (element.name.local) {
      case 'srgbClr':
        final val = element.attr('val');
        return val == null ? null : OoxmlColor.fromHex(val);
      case 'schemeClr':
        final slot = element.attr('val');
        return slot == null
            ? null
            : OoxmlColor.fromHex(resolveSchemeColor(slot));
      case 'sysClr':
        final last = element.attr('lastClr');
        return last == null ? null : OoxmlColor.fromHex(last);
      case 'prstClr':
        final name = element.attr('val');
        return name == null ? null : OoxmlColor.fromHex(_presetColor(name));
      case 'scrgbClr':
        // Percentage RGB in thousandths of a percent.
        final r = element.doubleAttr('r') / 100000 * 255;
        final g = element.doubleAttr('g') / 100000 * 255;
        final b = element.doubleAttr('b') / 100000 * 255;
        return OoxmlColor(r.round(), g.round(), b.round());
      default:
        return null;
    }
  }

  /// Applies `lumMod`, `lumOff`, `shade`, `tint`, `satMod` children in order.
  OoxmlColor _applyTransforms(OoxmlColor base, XmlElement colorElement) {
    var color = base;
    for (final transform in colorElement.childElements) {
      final amount = transform.intAttr('val') / 100000;
      switch (transform.name.local) {
        case 'lumMod':
          color = color.lumMod(amount);
        case 'lumOff':
          color = color.lumOff(amount);
        case 'shade':
          color = color.shade(amount);
        case 'tint':
          color = color.tint(amount);
        case 'satMod':
          color = color.satMod(amount);
        // alpha is handled by the caller, which needs it as a separate field.
      }
    }
    return color;
  }

  /// Alpha from a colour container, 0..1, defaulting to opaque.
  double resolveAlpha(XmlElement container) {
    final alpha = container.descendAll('alpha').firstOrNull;
    if (alpha == null) return 1.0;
    return (alpha.intAttr('val', fallback: 100000) / 100000).clamp(0.0, 1.0);
  }

  static String _aliasSlot(String slot) => switch (slot) {
        'tx1' => 'dk1',
        'bg1' => 'lt1',
        'tx2' => 'dk2',
        'bg2' => 'lt2',
        'phClr' => 'accent1', // placeholder colour, resolved by context
        _ => slot,
      };

  static String _defaultForSlot(String slot) => switch (slot) {
        'dk1' || 'dk2' => '#000000',
        'lt1' || 'lt2' => '#FFFFFF',
        'accent1' => '#4472C4',
        'accent2' => '#ED7D31',
        'accent3' => '#A5A5A5',
        'accent4' => '#FFC000',
        'accent5' => '#5B9BD5',
        'accent6' => '#70AD47',
        'hlink' => '#0563C1',
        'folHlink' => '#954F72',
        _ => '#000000',
      };

  /// The handful of preset colour names that appear in practice; the long tail
  /// falls back to black, recorded by the caller if it matters.
  static String _presetColor(String name) => switch (name.toLowerCase()) {
        'black' => '#000000',
        'white' => '#FFFFFF',
        'red' => '#FF0000',
        'green' => '#008000',
        'blue' => '#0000FF',
        'yellow' => '#FFFF00',
        'cyan' => '#00FFFF',
        'magenta' => '#FF00FF',
        'gray' || 'grey' => '#808080',
        'darkgray' || 'darkgrey' => '#A9A9A9',
        'lightgray' || 'lightgrey' => '#D3D3D3',
        'orange' => '#FFA500',
        'purple' => '#800080',
        _ => '#000000',
      };
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final it = iterator;
    return it.moveNext() ? it.current : null;
  }
}
