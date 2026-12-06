/// EMU, rotation, alpha and percentage conversions between OOXML and stage
/// space.
///
/// Stage space is logical pixels at 96 DPI, so one pixel is exactly 9525 EMU.
/// Signatures frozen by `.omo/contracts/ooxml-api.md` section 1.
library;

class UnitConverter {
  const UnitConverter._();

  static const int emuPerInch = 914400;
  static const int emuPerPoint = 12700;
  static const double pxPerInch = 96;
  static const int rotPerDegree = 60000;
  static const int alphaPerUnit = 100000;
  static const int pctPerUnit = 100000;

  static double get emuPerPx => emuPerInch / pxPerInch;

  static double emuToPx(num emu) => throw UnimplementedError();

  static int pxToEmu(num px) => throw UnimplementedError();

  static double emuToPoints(num emu) => throw UnimplementedError();

  static int pointsToEmu(num points) => throw UnimplementedError();

  static double rotToDeg(num rot) => throw UnimplementedError();

  static int degToRot(num deg) => throw UnimplementedError();

  static double alphaToDouble(num alpha) => throw UnimplementedError();

  static int doubleToAlpha(num value) => throw UnimplementedError();

  static double pctToDouble(num pct) => throw UnimplementedError();

  static int doubleToPct(num value) => throw UnimplementedError();
}
