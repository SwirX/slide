import 'package:slide/document/models/deck/slide_size.dart';
import 'package:slide/document/models/deck/theme_slots.dart';
import 'package:slide/document/models/slide.dart';

import 'package:slide/document/models/animation_curves.dart';

class Presentation {
  final String id;
  String title;
  final List<Slide> slides;
  final String? version;
  final String? author;
  final String? description;
  final String? savePath;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? thumbnailPath;

  /// User-created easing curves shared by every slide in the deck.
  final List<CurveDef> customCurves;

  /// Stage dimensions in logical pixels. Per-deck so a 4:3 import does not
  /// resize a 16:9 deck open in another window.
  SlideSize slideSize;

  /// Theme resolved from an imported deck. Null for decks authored in Slide,
  /// which fall back to the app palette.
  ThemeSlots? theme;

  Presentation({
    required this.id,
    required this.title,
    required this.slides,
    this.version,
    this.author,
    this.description,
    this.savePath,
    this.createdAt,
    this.updatedAt,
    this.thumbnailPath,
    List<CurveDef>? customCurves,
    this.slideSize = const SlideSize(),
    this.theme,
  }) : customCurves = customCurves ?? [];

  double get stageWidth => slideSize.width;

  double get stageHeight => slideSize.height;

  /// Returns a copy with the supplied fields replaced.
  ///
  /// Callers that mutate a deck (the editor, the MCP server) would otherwise
  /// rebuild the whole constructor by hand, which silently drops any field
  /// added later.
  Presentation copyWith({
    String? id,
    String? title,
    List<Slide>? slides,
    String? version,
    String? author,
    String? description,
    String? savePath,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? thumbnailPath,
    List<CurveDef>? customCurves,
    SlideSize? slideSize,
    ThemeSlots? theme,
  }) =>
      Presentation(
        id: id ?? this.id,
        title: title ?? this.title,
        slides: slides ?? this.slides,
        version: version ?? this.version,
        author: author ?? this.author,
        description: description ?? this.description,
        savePath: savePath ?? this.savePath,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        thumbnailPath: thumbnailPath ?? this.thumbnailPath,
        customCurves: customCurves ?? this.customCurves,
        slideSize: slideSize ?? this.slideSize,
        theme: theme ?? this.theme,
      );

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'slides': slides.map((slide) => slide.toJson()).toList(),
      'version': version,
      'author': author,
      'description': description,
      'savePath': savePath,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'thumbnailPath': thumbnailPath,
      'customCurves': customCurves.map((c) => c.toJson()).toList(),
      'slideSize': slideSize.toJson(),
      if (theme != null) 'theme': theme!.toJson(),
    };
  }

  factory Presentation.fromJson(Map<String, dynamic> json) {
    return Presentation(
      id: json['id'],
      title: json['title'],
      slides: (json['slides'] as List)
          .map((slideJson) => Slide.fromJson(slideJson))
          .toList(),
      version: json['version'],
      author: json['author'],
      description: json['description'],
      savePath: json['savePath'],
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'])
          : null,
      thumbnailPath: json['thumbnailPath'],
      customCurves: ((json['customCurves'] as List?) ?? [])
          .map((c) => CurveDef.fromJson(Map<String, dynamic>.from(c)))
          .toList(),
      // Absent in sldeck-1; the 16:9 default matches what those decks assumed.
      slideSize: json['slideSize'] is Map
          ? SlideSize.fromJson(
              Map<String, dynamic>.from(json['slideSize'] as Map))
          : const SlideSize(),
      theme: json['theme'] is Map
          ? ThemeSlots.fromJson(Map<String, dynamic>.from(json['theme'] as Map))
          : null,
    );
  }

  // Methods

  void addSlide(Slide slide) {
    slides.add(slide);
  }

  void removeSlide(String slideId) {
    slides.removeWhere((slide) => slide.id == slideId);
  }
}
