/// The placeholder roles a slide element can fill.
///
/// Recorded per element on import so export can re-emit `p:ph`, and so
/// layout-aware editing knows which box is the title.
enum PlaceholderType {
  title,
  subtitle,
  body,
  centerTitle,
  object,
  chart,
  table,
  media,
  date,
  footer,
  slideNumber;

  /// OOXML `p:ph@type` value.
  String get ooxmlType => switch (this) {
        title => 'title',
        subtitle => 'subTitle',
        body => 'body',
        centerTitle => 'ctrTitle',
        object => 'obj',
        chart => 'chart',
        table => 'tbl',
        media => 'media',
        date => 'dt',
        footer => 'ftr',
        slideNumber => 'sldNum',
      };

  String get label => switch (this) {
        title => 'Title',
        subtitle => 'Subtitle',
        body => 'Body',
        centerTitle => 'Centered title',
        object => 'Content',
        chart => 'Chart',
        table => 'Table',
        media => 'Media',
        date => 'Date',
        footer => 'Footer',
        slideNumber => 'Slide number',
      };

  /// True for the roles that carry the slide's own content rather than
  /// repeating deck furniture.
  bool get isContent => switch (this) {
        title || subtitle || body || centerTitle || object || chart || table ||
            media =>
          true,
        date || footer || slideNumber => false,
      };

  /// Unknown types map to [object]: the element keeps its geometry and stays
  /// editable rather than being dropped.
  static PlaceholderType fromOoxml(String? type) => switch (type) {
        'title' => title,
        'subTitle' => subtitle,
        'body' => body,
        'ctrTitle' => centerTitle,
        'obj' => object,
        'chart' => chart,
        'tbl' => table,
        'media' || 'clipArt' || 'pic' => media,
        'dt' => date,
        'ftr' => footer,
        'sldNum' => slideNumber,
        _ => object,
      };

  static PlaceholderType? fromName(String? name) {
    if (name == null) return null;
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }
}
