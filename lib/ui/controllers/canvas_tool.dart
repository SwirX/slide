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
  arrow;

  bool get isCreationTool => this != CanvasTool.select;
}
