/// EMU, rotation, alpha and percentage conversions between OOXML and stage
/// space.
///
/// Stage space is logical pixels at 96 DPI, so one pixel is exactly 9525 EMU.
/// These are the only unit conversions in the engine; every reader and writer
/// funnels through them so a rounding rule lives in one place.
library;

class UnitConverter {
  const UnitConverter._();

  /// EMU (English Metric Units) per inch. The OOXML master constant.
  static const int emuPerInch = 914400;

  /// EMU per typographic point (1/72 inch).
  static const int emuPerPoint = 12700;

  /// Logical pixels per inch. Flutter's logical pixel is defined at 96 DPI.
  static const double pxPerInch = 96;

  /// Rotation is stored in 60000ths of a degree.
  static const int rotPerDegree = 60000;

  /// Alpha and percentage are stored in 1000ths of a percent.
  static const int alphaPerUnit = 100000;
  static const int pctPerUnit = 100000;

  /// EMU per logical pixel: 914400 / 96 = 9525, exactly.
  static const double emuPerPx = emuPerInch / pxPerInch;

  static double emuToPx(num emu) => emu / emuPerPx;

  /// Rounds to the nearest whole EMU. A px value expressible in whole EMU
  /// round-trips exactly, which is what the plus-or-minus 1px gate measures
  /// against.
  static int pxToEmu(num px) => (px * emuPerPx).round();

  static double emuToPoints(num emu) => emu / emuPerPoint;

  static int pointsToEmu(num points) => (points * emuPerPoint).round();

  /// OOXML font sizes are in hundredths of a point (`sz="1800"` is 18pt).
  static double fontSizeToPoints(num hundredthsOfPoint) =>
      hundredthsOfPoint / 100;

  static int pointsToFontSize(num points) => (points * 100).round();

  static double rotToDeg(num rot) => rot / rotPerDegree;

  /// Normalises to 0..360 so a shape rotated -90 stores as 270, matching the
  /// model's rotation convention.
  static int degToRot(num deg) {
    final normalised = deg % 360;
    final positive = normalised < 0 ? normalised + 360 : normalised;
    return (positive * rotPerDegree).round();
  }

  static double alphaToDouble(num alpha) =>
      (alpha / alphaPerUnit).clamp(0.0, 1.0);

  static int doubleToAlpha(num value) =>
      (value.clamp(0.0, 1.0) * alphaPerUnit).round();

  static double pctToDouble(num pct) => pct / pctPerUnit;

  static int doubleToPct(num value) => (value * pctPerUnit).round();
}
