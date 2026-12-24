import 'package:slide/document/models/text/bullet_config.dart';

/// Paragraph-level formatting.
///
/// `lineSpacing` is a multiplier rather than points: OOXML expresses it both
/// ways, and normalising to a multiplier at the IO boundary keeps the renderer
/// from having to know the run font size.
class ParagraphStyle {
  static const String alignLeft = 'left';
  static const String alignCenter = 'center';
  static const String alignRight = 'right';
  static const String alignJustify = 'justify';

  static const Set<String> alignments = {
    alignLeft,
    alignCenter,
    alignRight,
    alignJustify,
  };

  /// OOXML permits nine outline levels.
  static const int maxLevel = 8;

  final String align;
  final BulletConfig? bullet;
  final int level;
  final double? lineSpacing;
  final double? spaceBefore;
  final double? spaceAfter;

  const ParagraphStyle({
    this.align = alignLeft,
    this.bullet,
    this.level = 0,
    this.lineSpacing,
    this.spaceBefore,
    this.spaceAfter,
  });

  bool get hasBullet => bullet?.isVisible ?? false;

  ParagraphStyle copyWith({
    String? align,
    BulletConfig? bullet,
    int? level,
    double? lineSpacing,
    double? spaceBefore,
    double? spaceAfter,
    bool clearBullet = false,
  }) =>
      ParagraphStyle(
        align: align ?? this.align,
        bullet: clearBullet ? null : (bullet ?? this.bullet),
        level: level ?? this.level,
        lineSpacing: lineSpacing ?? this.lineSpacing,
        spaceBefore: spaceBefore ?? this.spaceBefore,
        spaceAfter: spaceAfter ?? this.spaceAfter,
      );

  Map<String, dynamic> toJson() => {
        'al': align,
        if (bullet != null) 'bu': bullet!.toJson(),
        if (level != 0) 'lvl': level,
        if (lineSpacing != null) 'ls': lineSpacing,
        if (spaceBefore != null) 'sb': spaceBefore,
        if (spaceAfter != null) 'sa': spaceAfter,
      };

  factory ParagraphStyle.fromJson(Map<String, dynamic> json) {
    final rawAlign = json['al'] as String?;
    final rawLevel = (json['lvl'] as num?)?.toInt() ?? 0;
    return ParagraphStyle(
      align: alignments.contains(rawAlign) ? rawAlign! : alignLeft,
      bullet: json['bu'] is Map
          ? BulletConfig.fromJson(Map<String, dynamic>.from(json['bu'] as Map))
          : null,
      level: rawLevel.clamp(0, maxLevel),
      lineSpacing: (json['ls'] as num?)?.toDouble(),
      spaceBefore: (json['sb'] as num?)?.toDouble(),
      spaceAfter: (json['sa'] as num?)?.toDouble(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ParagraphStyle &&
      other.align == align &&
      other.bullet == bullet &&
      other.level == level &&
      other.lineSpacing == lineSpacing &&
      other.spaceBefore == spaceBefore &&
      other.spaceAfter == spaceAfter;

  @override
  int get hashCode => Object.hash(
        align,
        bullet,
        level,
        lineSpacing,
        spaceBefore,
        spaceAfter,
      );
}
