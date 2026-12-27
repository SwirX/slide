/// Active canvas interaction mode. Creation tools turn a pointer drag on
/// empty canvas into a new element, then fall back to [select].
enum CanvasTool {
  select,
  text,
  image,
  pen,
  rectangle,
  circle,
  triangle,
  star,
  line,
  arrow,
  chart,
  table;

  /// Tools that follow a drag-then-create gesture on empty canvas.
  ///
  /// [chart] and [table] are excluded: their useful size depends on their
  /// content, so drawing a box for them and resizing it later is two more steps
  /// than just inserting a sensible default and editing the data.
  bool get isCreationTool =>
      this != CanvasTool.select && !insertsOnSelect;

  /// Tools that insert a ready-made element the moment they are chosen, because
  /// a drag would only produce a box the user then has to resize.
  bool get insertsOnSelect => this == CanvasTool.chart || this == CanvasTool.table;
}