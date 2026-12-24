/// One data series in a chart.
class ChartSeries {
  final String name;
  final List<num> values;

  /// Null means "take the theme accent for this series index".
  final String? colorHex;

  const ChartSeries({
    required this.name,
    this.values = const [],
    this.colorHex,
  });

  bool get isEmpty => values.isEmpty;

  num get maxValue =>
      values.isEmpty ? 0 : values.reduce((a, b) => a > b ? a : b);

  num get minValue =>
      values.isEmpty ? 0 : values.reduce((a, b) => a < b ? a : b);

  num get total => values.fold<num>(0, (sum, value) => sum + value);

  ChartSeries copyWith({
    String? name,
    List<num>? values,
    String? colorHex,
    bool clearColor = false,
  }) =>
      ChartSeries(
        name: name ?? this.name,
        values: values ?? this.values,
        colorHex: clearColor ? null : (colorHex ?? this.colorHex),
      );

  Map<String, dynamic> toJson() => {
        'n': name,
        'v': values,
        if (colorHex != null) 'c': colorHex,
      };

  factory ChartSeries.fromJson(Map<String, dynamic> json) => ChartSeries(
        name: json['n'] as String? ?? '',
        values: [
          for (final value in (json['v'] as List?) ?? const [])
            if (value is num) value,
        ],
        colorHex: json['c'] as String?,
      );

  @override
  bool operator ==(Object other) =>
      other is ChartSeries &&
      other.name == name &&
      other.colorHex == colorHex &&
      _valuesEqual(other.values, values);

  static bool _valuesEqual(List<num> a, List<num> b) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(name, colorHex, values.length);
}
