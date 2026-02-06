import 'dart:io';

import 'package:flutter/material.dart' hide Element;
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/pen_element.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/painters/pen_painter.dart';
import 'package:slide/ui/painters/shape_painter.dart';
import 'package:slide/ui/utils/text_style_resolver.dart';

/// Static, gesture-free rendering of an element tree, shared by the editor
/// canvas (via ElementWidget composition) and the presentation player.
class ElementContentView extends StatelessWidget {
  final Element element;

  const ElementContentView({super.key, required this.element});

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
    return const SizedBox.shrink();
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
