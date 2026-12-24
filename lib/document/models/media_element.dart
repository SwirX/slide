import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';

enum MediaSource { network, file }

/// Base state shared by video and audio elements.
class MediaElement extends Element {
  final String mediaUrl;
  final MediaSource mediaSource;

  /// Autoplay when the slide appears during a presentation.
  final bool autoplay;
  final bool loop;
  final double volume; // 0..1

  MediaElement({
    required super.id,
    required super.type,
    this.mediaUrl = '',
    this.mediaSource = MediaSource.file,
    this.autoplay = false,
    this.loop = false,
    this.volume = 1.0,
    super.boundingBox = const [50, 50, 320, 180],
    super.rotation = 0,
    super.cornerRadius = 0,
    super.opacity = 1.0,
    super.fillColorHex = '#2196F3',
    super.strokeColorHex,
    super.strokeWidth = 0.0,
    super.name,
    super.anchorX = 0.5,
    super.anchorY = 0.5,
  });

  Map<String, dynamic> baseMediaJson() => {
        'mediaUrl': mediaUrl,
        'mediaSource': mediaSource.name,
        'autoplay': autoplay,
        'loop': loop,
        'volume': volume,
        'boundingBox': boundingBox,
        'anchorX': anchorX,
        'anchorY': anchorY,
        'rotation': rotation,
        'cornerRadius': cornerRadius,
        'opacity': opacity,
        'fillColorHex': fillColorHex,
        'strokeColorHex': strokeColorHex,
        'strokeWidth': strokeWidth,
        'name': name,
      };

  /// Subclasses re-wrap via [rebuild] so the concrete runtime type survives.
  MediaElement copyWith({
    String? mediaUrl,
    MediaSource? mediaSource,
    bool? autoplay,
    bool? loop,
    double? volume,
    List<double>? boundingBox,
    double? rotation,
    double? cornerRadius,
    double? opacity,
    String? fillColorHex,
    String? strokeColorHex,
    double? strokeWidth,
    double? anchorX,
    double? anchorY,
    String? name,
  }) =>
      rebuild(
        mediaUrl: mediaUrl ?? this.mediaUrl,
        mediaSource: mediaSource ?? this.mediaSource,
        autoplay: autoplay ?? this.autoplay,
        loop: loop ?? this.loop,
        volume: volume ?? this.volume,
        boundingBox: boundingBox ?? this.boundingBox,
        rotation: rotation ?? this.rotation,
        cornerRadius: cornerRadius ?? this.cornerRadius,
        opacity: opacity ?? this.opacity,
        fillColorHex: fillColorHex ?? this.fillColorHex,
        strokeColorHex: strokeColorHex ?? this.strokeColorHex,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        anchorX: anchorX ?? this.anchorX,
        anchorY: anchorY ?? this.anchorY,
        name: name ?? this.name,
      );

  /// Hook subclasses override to construct their own type with new fields.
  MediaElement rebuild({
    String? mediaUrl,
    MediaSource? mediaSource,
    bool? autoplay,
    bool? loop,
    double? volume,
    List<double>? boundingBox,
    double? rotation,
    double? cornerRadius,
    double? opacity,
    String? fillColorHex,
    String? strokeColorHex,
    double? strokeWidth,
    double? anchorX,
    double? anchorY,
    String? name,
  }) =>
      this;
 
  static (String, MediaSource, bool, bool, double, List<double>, String?)
      baseMediaFromJson(Map<String, dynamic> json) {
    return (
      json['mediaUrl'] ?? '',
      json['mediaSource'] == 'network' ? MediaSource.network : MediaSource.file,
      json['autoplay'] as bool? ?? false,
      json['loop'] as bool? ?? false,
      (json['volume'] as num?)?.toDouble() ?? 1.0,
      Element.readBoundingBox(json['boundingBox'], const [50, 50, 320, 180]),
      json['name'] as String?,
    );
  }
}

class VideoElement extends MediaElement {
  VideoElement({
    required super.id,
    super.type = ElementType.video,
    super.mediaUrl,
    super.mediaSource,
    super.autoplay,
    super.loop,
    super.volume,
    super.boundingBox,
    super.rotation,
    super.cornerRadius,
    super.opacity,
    super.fillColorHex,
    super.strokeColorHex,
    super.strokeWidth,
    super.name,
    super.anchorX,
    super.anchorY,
  });

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        ...baseMediaJson(),
      };

  factory VideoElement.fromJson(Map<String, dynamic> json) {
    final v = MediaElement.baseMediaFromJson(json);
    return VideoElement(
      id: json['id'],
      mediaUrl: v.$1,
      mediaSource: v.$2,
      autoplay: v.$3,
      loop: v.$4,
      volume: v.$5,
      boundingBox: v.$6,
      name: v.$7,
    );
  }

  @override
  MediaElement rebuild({
    String? mediaUrl,
    MediaSource? mediaSource,
    bool? autoplay,
    bool? loop,
    double? volume,
    List<double>? boundingBox,
    double? rotation,
    double? cornerRadius,
    double? opacity,
    String? fillColorHex,
    String? strokeColorHex,
    double? strokeWidth,
    double? anchorX,
    double? anchorY,
    String? name,
  }) =>
      VideoElement(
        id: id,
        mediaUrl: mediaUrl ?? this.mediaUrl,
        mediaSource: mediaSource ?? this.mediaSource,
        autoplay: autoplay ?? this.autoplay,
        loop: loop ?? this.loop,
        volume: volume ?? this.volume,
        boundingBox: boundingBox ?? this.boundingBox,
        rotation: rotation ?? this.rotation,
        cornerRadius: cornerRadius ?? this.cornerRadius,
        opacity: opacity ?? this.opacity,
        fillColorHex: fillColorHex ?? this.fillColorHex,
        strokeColorHex: strokeColorHex ?? this.strokeColorHex,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        anchorX: anchorX ?? this.anchorX,
        anchorY: anchorY ?? this.anchorY,
        name: name ?? this.name,
      );
}

class AudioElement extends MediaElement {
  AudioElement({
    required super.id,
    super.type = ElementType.audio,
    super.mediaUrl,
    super.mediaSource,
    super.autoplay,
    super.loop,
    super.volume,
    super.boundingBox = const [60, 60, 260, 56],
    super.rotation,
    super.cornerRadius,
    super.opacity,
    super.fillColorHex,
    super.strokeColorHex,
    super.strokeWidth,
    super.name,
    super.anchorX,
    super.anchorY,
  });

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        ...baseMediaJson(),
      };

  factory AudioElement.fromJson(Map<String, dynamic> json) {
    final v = MediaElement.baseMediaFromJson(json);
    return AudioElement(
      id: json['id'],
      mediaUrl: v.$1,
      mediaSource: v.$2,
      autoplay: v.$3,
      loop: v.$4,
      volume: v.$5,
      boundingBox: v.$6,
      name: v.$7,
    );
  }

  @override
  MediaElement rebuild({
    String? mediaUrl,
    MediaSource? mediaSource,
    bool? autoplay,
    bool? loop,
    double? volume,
    List<double>? boundingBox,
    double? rotation,
    double? cornerRadius,
    double? opacity,
    String? fillColorHex,
    String? strokeColorHex,
    double? strokeWidth,
    double? anchorX,
    double? anchorY,
    String? name,
  }) =>
      AudioElement(
        id: id,
        mediaUrl: mediaUrl ?? this.mediaUrl,
        mediaSource: mediaSource ?? this.mediaSource,
        autoplay: autoplay ?? this.autoplay,
        loop: loop ?? this.loop,
        volume: volume ?? this.volume,
        boundingBox: boundingBox ?? this.boundingBox,
        rotation: rotation ?? this.rotation,
        cornerRadius: cornerRadius ?? this.cornerRadius,
        opacity: opacity ?? this.opacity,
        fillColorHex: fillColorHex ?? this.fillColorHex,
        strokeColorHex: strokeColorHex ?? this.strokeColorHex,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        anchorX: anchorX ?? this.anchorX,
        anchorY: anchorY ?? this.anchorY,
        name: name ?? this.name,
      );
}
