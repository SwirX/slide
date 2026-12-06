/// What the OOXML importer did with a feature it cannot represent natively.
///
/// Defined ahead of the rest of model v2 because the Wave 0 engine contract
/// needs it for [ImportOptions] defaults; the field layout matches
/// `.omo/contracts/model-v2.md` section 1.8 exactly.
enum FallbackStrategy {
  /// Rasterized into an ImageElement: visually faithful, not editable.
  renderAsImage,

  /// Decomposed into a GroupElement of native shapes: editable, approximate.
  groupShapes,

  /// Omitted entirely. Always accompanied by a dropped-severity warning.
  drop,
}
