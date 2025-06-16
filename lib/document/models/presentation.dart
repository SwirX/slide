import 'package:slide/document/models/slide.dart';

class Presentation {
  final String id;
  final String title;
  final List<Slide> slides;
  final String? version;
  final String? author;
  final String? description;
  final String? savePath;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? thumbnailPath;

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
  });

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
