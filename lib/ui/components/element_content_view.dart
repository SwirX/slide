import 'dart:io';

import 'package:flutter/material.dart' hide Element, TableCell;
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:slide/core/constants/enums.dart';
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/media_element.dart';
import 'package:slide/document/models/pen_element.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/table/table_element.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/painters/pen_painter.dart';
import 'package:slide/ui/components/table_view.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/painters/shape_painter.dart';
import 'package:slide/ui/painters/chart_painter.dart';
import 'package:slide/ui/utils/text_style_resolver.dart';

/// Static, gesture-free rendering of an element tree, shared by the editor
/// canvas (via ElementWidget composition) and the presentation player.
class ElementContentView extends StatelessWidget {
  final Element element;

  /// When true (presentation mode) tapping media toggles playback; the
  /// editor canvas keeps gestures for selection instead.
  final bool interactiveMedia;

  const ElementContentView({
    super.key,
    required this.element,
    this.interactiveMedia = false,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: element.opacity.clamp(0.0, 1.0),
      child: _buildRaw(element),
    );
  }

  Widget _buildRaw(Element element) {
    if (element is TextElement) {
      final resolved = resolveTextLayout(element);
      return SizedBox.expand(
        child: Align(
          alignment: resolved.boxAlignment,
          child: Text(
            element.text,
            style: resolved.style,
            strutStyle: resolved.strutStyle,
            textAlign: resolved.textAlign,
          ),
        ),
      );
    }
    if (element is ImageElement) {
      // Empty URL means the frame has no image yet: render the stand-in.
      if (element.imageUrl.isEmpty) return _ImagePlaceholder();
      switch (element.imageSource) {
        case ImageSource.file:
          return Image.file(File(element.imageUrl), fit: BoxFit.fill);
        case ImageSource.network:
          return Image.network(element.imageUrl, fit: BoxFit.fill);
      }
    }
    if (element is ShapeElement) {
      return CustomPaint(
        size: Size.infinite,
        painter: ShapePainter(
          shapeType: element.shapeType,
          fillColor: parseHexColor(element.fillColorHex),
          strokeColor:
              element.strokeColorHex != null ? parseHexColor(element.strokeColorHex!) : null,
          strokeWidth: element.strokeWidth,
          cornerRadius: element.cornerRadius,
          flipX: element.boundingBox[2] < 0,
          flipY: element.boundingBox[3] < 0,
        ),
      );
    }
    if (element is PenElement) {
      return CustomPaint(
        size: Size.infinite,
        painter: PenPainter.forElement(element),
      );
    }
    if (element is GroupElement) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          for (final child in element.elements)
            Positioned(
              left: child.boundingBox[0] - element.boundingBox[0],
              top: child.boundingBox[1] - element.boundingBox[1],
              width: child.boundingBox[2],
              height: child.boundingBox[3],
              child: ElementContentView(element: child),
            ),
        ],
      );
    }
    if (element is MediaElement) {
      return _MediaElementView(element: element, interactive: interactiveMedia);
    }
    if (element is TableElement) {
      return SizedBox.expand(child: TableView(table: element));
    }
    if (element is ChartElement) {
      return CustomPaint(
        size: Size.infinite,
        painter: ChartPainter(chart: element),
      );
    }
    return const SizedBox.shrink();
  }
}

/// Video/audio playback. Each view owns its [Player]; media_kit is lazy so
/// decks without media pay nothing, and a missing native backend degrades
/// to the placeholder instead of crashing.
class _MediaElementView extends StatefulWidget {
  final MediaElement element;
  final bool interactive;

  const _MediaElementView({required this.element, required this.interactive});

  @override
  State<_MediaElementView> createState() => _MediaElementViewState();
}

class _MediaElementViewState extends State<_MediaElementView> {
  Player? _player;
  VideoController? _controller;
  bool _failed = false;

  MediaElement get element => widget.element;

  bool get _isVideo => element.type == ElementType.video;

  String get _resolvedPath {
    if (element.mediaSource == MediaSource.network) return element.mediaUrl;
    return element.mediaUrl;
  }

  @override
  void initState() {
    super.initState();
    if (element.mediaUrl.isEmpty) return;
    try {
      final player = Player();
      player.setVolume(element.volume * 100);
      player.open(Media(_resolvedPath), play: element.autoplay && widget.interactive);
      if (element.loop) {
        player.setPlaylistMode(PlaylistMode.single);
      }
      _player = player;
      if (_isVideo) _controller = VideoController(player);
    } catch (_) {
      _failed = true;
    }
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  void _toggle() {
    final p = _player;
    if (p == null) return;
    (p.state.playing) ? p.pause() : p.play();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (element.mediaUrl.isEmpty || _failed || _player == null) {
      return _MediaPlaceholder(
          isVideo: _isVideo,
          label: element.mediaUrl.isEmpty
              ? (widget.element.name ?? (_isVideo ? 'Video' : 'Audio'))
              : element.mediaUrl.split(Platform.pathSeparator).last);
    }
    if (_isVideo) {
      final video = ClipRRect(
        borderRadius: BorderRadius.circular(element.cornerRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            FittedBox(
              fit: BoxFit.fill,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: element.boundingBox[2],
                height: element.boundingBox[3],
                child: Video(controller: _controller!),
              ),
            ),
            // Tap layer for presentations; editor keeps selection gestures.
            if (widget.interactive)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggle,
                ),
              ),
          ],
        ),
      );
      return video;
    }
    // Audio: compact transport bar.
    final playing = _player?.state.playing ?? false;
    final title = element.mediaUrl.split(Platform.pathSeparator).last;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(element.cornerRadius > 0
            ? element.cornerRadius
            : 8),
      ),
      child: Row(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.interactive ? _toggle : null,
            child: Icon(
              playing ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded,
              size: 26,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: Ds.family, fontSize: 11,
                  color: Colors.white),
            ),
          ),
          StreamBuilder<Duration>(
            stream: _player!.stream.position,
            builder: (context, snap) {
              final d = snap.data ?? Duration.zero;
              String two(int n) => n.toString().padLeft(2, '0');
              return Text('${two(d.inMinutes)}:${two(d.inSeconds.remainder(60))}',
                  style: TextStyle(fontFamily: Ds.family, fontSize: 10,
                      color: Colors.white60));
            },
          ),
        ],
      ),
    );
  }
}

class _MediaPlaceholder extends StatelessWidget {
  final bool isVideo;
  final String label;

  const _MediaPlaceholder({required this.isVideo, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF202024),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isVideo ? Icons.videocam_outlined : Icons.audiotrack_rounded,
              size: 22, color: Colors.white38),
          const SizedBox(height: 4),
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: Ds.family, fontSize: 9.5,
                    color: Colors.white38)),
          ),
        ],
      ),
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const ImagePlaceholderView();
  }
}

/// Neutral stand-in shown until the user picks a real image source.
class ImagePlaceholderView extends StatelessWidget {
  const ImagePlaceholderView({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF2A2A2E),
      child: Center(
        child: Icon(Icons.image_outlined,
            size: 42, color: Colors.white.withValues(alpha: 0.35)),
      ),
    );
  }
}
