import 'package:slide/document/models/text/run_style.dart';

/// The smallest span of uniformly styled text.
///
/// Empty-text runs are legal and preserved: PowerPoint uses them to carry
/// trailing formatting that the next typed character should inherit.
class TextRun {
  final String text;
  final RunStyle style;

  const TextRun({required this.text, this.style = const RunStyle()});

  bool get isEmpty => text.isEmpty;

  TextRun copyWith({String? text, RunStyle? style}) =>
      TextRun(text: text ?? this.text, style: style ?? this.style);

  Map<String, dynamic> toJson() => {'t': text, 's': style.toJson()};

  factory TextRun.fromJson(Map<String, dynamic> json) => TextRun(
        text: json['t'] as String? ?? '',
        style: json['s'] is Map
            ? RunStyle.fromJson(Map<String, dynamic>.from(json['s'] as Map))
            : const RunStyle(),
      );

  /// Concatenates the text of [runs], which is what the legacy flat `text`
  /// field exposes.
  static String joinText(Iterable<TextRun> runs) =>
      runs.map((run) => run.text).join();

  /// Collapses adjacent runs that share a style.
  ///
  /// Editing operations naturally fragment runs; merging keeps the JSON small
  /// and makes golden snapshots stable regardless of edit order.
  static List<TextRun> coalesce(List<TextRun> runs) {
    if (runs.length < 2) return List.of(runs);
    final merged = <TextRun>[runs.first];
    for (final run in runs.skip(1)) {
      final previous = merged.last;
      if (previous.style == run.style) {
        merged[merged.length - 1] =
            previous.copyWith(text: previous.text + run.text);
      } else {
        merged.add(run);
      }
    }
    return merged;
  }

  @override
  bool operator ==(Object other) =>
      other is TextRun && other.text == text && other.style == style;

  @override
  int get hashCode => Object.hash(text, style);
}
