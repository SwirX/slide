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
  }) : customCurves = customCurves ?? [];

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
