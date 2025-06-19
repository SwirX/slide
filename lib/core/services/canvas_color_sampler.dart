import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Captures a snapshot of a RepaintBoundary once and answers pixel color
/// queries for eyedropper sampling without re-rendering on every mouse move.
class CanvasColorSampler {
  final Uint8List _rgbaBytes;
  final int _width;
  final int _height;
  final double _pixelRatio;

  const CanvasColorSampler._(
    this._rgbaBytes,
    this._width,
    this._height,
    this._pixelRatio,
  );

  static Future<CanvasColorSampler?> capture(GlobalKey boundaryKey) async {
    final BuildContext? context = boundaryKey.currentContext;
    final RenderRepaintBoundary? boundary =
        context?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null || !boundary.attached || boundary.size.isEmpty) {
      return null;
    }

    // pixelRatio 1 keeps logical coordinates equal to pixel coordinates.
    final ui.Image image = await boundary.toImage(pixelRatio: 1.0);
    final ByteData? byteData =
        await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (byteData == null) {
      image.dispose();
      return null;
    }

    final sampler = CanvasColorSampler._(
      byteData.buffer.asUint8List(),
      image.width,
      image.height,
      1.0,
    );
    image.dispose();
    return sampler;
  }

  Color? sampleAt(Offset localPosition) {
    final int pixelX = (localPosition.dx * _pixelRatio).floor();
    final int pixelY = (localPosition.dy * _pixelRatio).floor();
    if (pixelX < 0 ||
        pixelY < 0 ||
        pixelX >= _width ||
        pixelY >= _height) {
      return null;
    }
    final int index = (pixelY * _width + pixelX) * 4;
    return Color.fromARGB(
      _rgbaBytes[index + 3],
      _rgbaBytes[index],
      _rgbaBytes[index + 1],
      _rgbaBytes[index + 2],
    );
  }

  void dispose() {}
}
