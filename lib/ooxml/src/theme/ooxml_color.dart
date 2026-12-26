import 'dart:math' as math;

/// Colour helpers for OOXML colour resolution.
///
/// OOXML colours are hex `RRGGBB`, and colour transforms (`lumMod`, `shade`,
/// `tint`) operate in ways that need HSL or linear-RGB maths. Kept free of
/// Flutter's `Color` so the engine layer has no UI dependency.
class OoxmlColor {
  const OoxmlColor(this.r, this.g, this.b);

  final int r;
  final int g;
  final int b;

  static OoxmlColor fromHex(String hex) {
    var value = hex.replaceFirst('#', '').trim();
    if (value.length == 8) value = value.substring(2); // drop alpha
    if (value.length != 6) return const OoxmlColor(0, 0, 0);
    final parsed = int.tryParse(value, radix: 16) ?? 0;
    return OoxmlColor(
      (parsed >> 16) & 0xFF,
      (parsed >> 8) & 0xFF,
      parsed & 0xFF,
    );
  }

  String toHex() {
    String two(int v) => v.clamp(0, 255).toRadixString(16).padLeft(2, '0');
    return '#${two(r)}${two(g)}${two(b)}'.toUpperCase();
  }

  /// `lumMod`: multiplies luminance. OOXML applies it in linear space.
  OoxmlColor lumMod(double factor) => _mapLinear((c) => c * factor);

  /// `lumOff`: adds to luminance.
  OoxmlColor lumOff(double offset) => _mapLinear((c) => c + offset);

  /// `shade`: darkens toward black by mixing in linear space.
  OoxmlColor shade(double factor) => _mapLinear((c) => c * factor);

  /// `tint`: lightens toward white in linear space.
  OoxmlColor tint(double factor) =>
      _mapLinear((c) => c * factor + (1 - factor));

  /// `satMod`: scales saturation in HSL.
  OoxmlColor satMod(double factor) {
    final hsl = _toHsl();
    return _fromHsl(hsl.$1, (hsl.$2 * factor).clamp(0.0, 1.0), hsl.$3);
  }

  OoxmlColor _mapLinear(double Function(double) transform) {
    double channel(int srgb) {
      final linear = _srgbToLinear(srgb / 255);
      return _linearToSrgb(transform(linear).clamp(0.0, 1.0)) * 255;
    }

    return OoxmlColor(
      channel(r).round(),
      channel(g).round(),
      channel(b).round(),
    );
  }

  static double _srgbToLinear(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

  static double _linearToSrgb(double c) => c <= 0.0031308
      ? c * 12.92
      : 1.055 * math.pow(c, 1 / 2.4).toDouble() - 0.055;

  (double, double, double) _toHsl() {
    final rf = r / 255, gf = g / 255, bf = b / 255;
    final max = math.max(rf, math.max(gf, bf));
    final min = math.min(rf, math.min(gf, bf));
    final delta = max - min;
    final l = (max + min) / 2;
    if (delta == 0) return (0, 0, l);
    final s = l < 0.5 ? delta / (max + min) : delta / (2 - max - min);
    double h;
    if (max == rf) {
      h = ((gf - bf) / delta) % 6;
    } else if (max == gf) {
      h = (bf - rf) / delta + 2;
    } else {
      h = (rf - gf) / delta + 4;
    }
    return (h * 60, s, l);
  }

  static OoxmlColor _fromHsl(double h, double s, double l) {
    final c = (1 - (2 * l - 1).abs()) * s;
    final x = c * (1 - (((h / 60) % 2) - 1).abs());
    final m = l - c / 2;
    double rf = 0, gf = 0, bf = 0;
    if (h < 60) {
      rf = c;
      gf = x;
    } else if (h < 120) {
      rf = x;
      gf = c;
    } else if (h < 180) {
      gf = c;
      bf = x;
    } else if (h < 240) {
      gf = x;
      bf = c;
    } else if (h < 300) {
      rf = x;
      bf = c;
    } else {
      rf = c;
      bf = x;
    }
    return OoxmlColor(
      ((rf + m) * 255).round(),
      ((gf + m) * 255).round(),
      ((bf + m) * 255).round(),
    );
  }
}
