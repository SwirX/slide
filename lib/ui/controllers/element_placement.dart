import 'dart:math' as math;

import 'package:slide/document/models/element.dart';

/// Where a newly inserted element is placed.
///
/// Insertion used to hand every new element the constructor default of
/// `[50, 50, 200, 50]`, so an image dropped via the context menu landed in the
/// top-left corner at text-box proportions regardless of where the user
/// clicked. This resolves a real position instead.
class ElementPlacement {
  const ElementPlacement._();

  /// Fraction of the stage a new element occupies when nothing else constrains
  /// it. Large enough to be obviously present, small enough to leave room.
  static const double defaultStageFraction = 0.34;

  /// Cascade step for repeat insertions, in stage pixels.
  ///
  /// Without it, inserting three images in a row stacks them exactly on top of
  /// each other and the first two look lost.
  static const double cascadeStep = 28;

  /// Keeps a new element fully on stage with this much breathing room.
  static const double edgeMargin = 24;

  /// Box for an element inserted at [anchor] in stage coordinates.
  ///
  /// [anchor] is the point the user acted on (a right-click, a paste caret, a
  /// drop point). When null the element is centred on the stage.
  ///
  /// [naturalSize] is the content's own aspect, used for images and video so a
  /// portrait photo does not arrive stretched into a landscape box.
  static List<double> boxFor({
    required double stageWidth,
    required double stageHeight,
    ({double width, double height})? naturalSize,
    ({double x, double y})? anchor,
    double stageFraction = defaultStageFraction,
    int cascadeIndex = 0,
  }) {
    final size = _fittedSize(
      stageWidth: stageWidth,
      stageHeight: stageHeight,
      naturalSize: naturalSize,
      stageFraction: stageFraction,
    );

    final offset = cascadeIndex * cascadeStep;

    // Anchor at the element's centre, which is where a user expects the thing
    // they just placed to appear relative to their click.
    final rawLeft = anchor == null
        ? (stageWidth - size.width) / 2 + offset
        : anchor.x - size.width / 2 + offset;
    final rawTop = anchor == null
        ? (stageHeight - size.height) / 2 + offset
        : anchor.y - size.height / 2 + offset;

    return [
      _clampAxis(rawLeft, size.width, stageWidth),
      _clampAxis(rawTop, size.height, stageHeight),
      size.width,
      size.height,
    ];
  }

  /// Box for a text element, which is wide and short rather than square.
  static List<double> textBoxFor({
    required double stageWidth,
    required double stageHeight,
    ({double x, double y})? anchor,
    int cascadeIndex = 0,
  }) {
    final width = math.min(stageWidth * 0.46, 640.0);
    final height = math.min(stageHeight * 0.12, 96.0);
    final offset = cascadeIndex * cascadeStep;

    final rawLeft = anchor == null
        ? (stageWidth - width) / 2 + offset
        : anchor.x - width / 2 + offset;
    final rawTop = anchor == null
        ? (stageHeight - height) / 2 + offset
        : anchor.y - height / 2 + offset;

    return [
      _clampAxis(rawLeft, width, stageWidth),
      _clampAxis(rawTop, height, stageHeight),
      width,
      height,
    ];
  }

  /// Fits [naturalSize] inside [stageFraction] of the stage, preserving aspect.
  static ({double width, double height}) _fittedSize({
    required double stageWidth,
    required double stageHeight,
    ({double width, double height})? naturalSize,
    required double stageFraction,
  }) {
    final budgetWidth = stageWidth * stageFraction;
    final budgetHeight = stageHeight * stageFraction;

    if (naturalSize == null ||
        naturalSize.width <= 0 ||
        naturalSize.height <= 0) {
      return (width: budgetWidth, height: budgetHeight);
    }

    final scale = math.min(
      budgetWidth / naturalSize.width,
      budgetHeight / naturalSize.height,
    );
    return (
      width: naturalSize.width * scale,
      height: naturalSize.height * scale,
    );
  }

  /// Pins [origin] so the element stays on stage when the click was near an edge.
  static double _clampAxis(double origin, double extent, double stageExtent) {
    if (extent >= stageExtent) return 0;
    final maximum = stageExtent - extent - edgeMargin;
    return origin.clamp(edgeMargin, math.max(edgeMargin, maximum));
  }

  /// How many elements already sit at roughly [box]'s origin.
  ///
  /// Used to pick a cascade index so repeat insertions fan out instead of
  /// stacking. Compares origins with a tolerance rather than exactly, because a
  /// previous cascade step has already moved them.
  static int cascadeIndexFor(
    Iterable<Element> existing, {
    required double left,
    required double top,
  }) {
    var index = 0;
    var searching = true;
    while (searching && index < 12) {
      final candidateLeft = left + index * cascadeStep;
      final candidateTop = top + index * cascadeStep;
      searching = existing.any((element) {
        final box = element.boundingBox;
        if (box.length < 2) return false;
        return (box[0] - candidateLeft).abs() < cascadeStep / 2 &&
            (box[1] - candidateTop).abs() < cascadeStep / 2;
      });
      if (searching) index++;
    }
    return index;
  }
}
