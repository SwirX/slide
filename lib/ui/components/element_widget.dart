import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/services.dart';
import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/media_element.dart';
import 'package:slide/document/models/pen_element.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/components/dashed_rect.dart';
import 'package:slide/ui/components/element_content_view.dart';
import 'package:slide/ui/painters/pen_painter.dart';
import 'package:slide/ui/painters/shape_painter.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/utils/text_style_resolver.dart';

class ElementWidget extends StatefulWidget {
  final Element element;
  final bool isSelected;
  final VoidCallback onSelect;
  final ValueChanged<Element> onUpdate;

  /// Whether selection chrome paints.
  ///
  /// Separate from [isSelected] so a thumbnail capture can hide handles for one
  /// frame without disturbing the selection model. Clearing the selection to
  /// take a screenshot caused a visible flicker and two full-page rebuilds.
  final bool showChrome;

  const ElementWidget({
    super.key,
    required this.element,
    required this.isSelected,
    required this.onSelect,
    required this.onUpdate,
    this.showChrome = true,
  });

  @override
  State<ElementWidget> createState() => _ElementWidgetState();
}

class _ElementWidgetState extends State<ElementWidget> {
  Offset? _dragStartPos;
  double _initialX = 0;
  double _initialY = 0;
  double _initialW = 0;
  double _initialH = 0;
  double _initialRotation = 0;
  double _initialCornerRadius = 0;
  double _initialAnchorX = 0.5;
  double _initialAnchorY = 0.5;
  Offset? _rotationCenter;
  double _startRotationAngle = 0;
  bool pressed = false;

  /// Chrome paints only when the element is selected and chrome is not
  /// suppressed for a capture.
  bool get _chromeVisible => widget.isSelected && widget.showChrome;

  // Resize modifiers, read live so they can be pressed mid-drag.
  //   Shift = keep the current aspect ratio (corner drags)
  //   Alt   = resize symmetrically around the center (both sides move)
  bool get _aspectLock => HardwareKeyboard.instance.isShiftPressed;
  bool get _symmetric => HardwareKeyboard.instance.isAltPressed;

  /// Shared corner-resize math. [corner] is (-1,-1)..(1,1); [dx]/[dy] are
  /// raw pointer deltas since the drag started.
  void _applyCornerResize(Alignment corner, double dx, double dy) {
    final double rawW = _initialW + corner.x * dx;
    final double rawH = _initialH + corner.y * dy;
    double newW = rawW.clamp(30.0, 2000.0);
    double newH = rawH.clamp(30.0, 2000.0);

    if (_aspectLock && _initialH > 0) {
      final ratio = _initialW / _initialH;
      // The dominant axis drives; the other follows the initial ratio.
      if ((rawW - _initialW).abs() >= (rawH - _initialH).abs()) {
        newH = (newW / ratio).clamp(30.0, 2000.0);
      } else {
        newW = (newH * ratio).clamp(30.0, 2000.0);
      }
    }

    double newX = _initialX + (corner.x < 0 ? _initialW - newW : 0);
    double newY = _initialY + (corner.y < 0 ? _initialH - newH : 0);
    if (_symmetric) {
      newX = _initialX + (_initialW - newW) / 2;
      newY = _initialY + (_initialH - newH) / 2;
    }
    widget.onUpdate(_copyElementBox([newX, newY, newW, newH]));
  }

  /// Shared single-axis resize. [positive] mirrors which side is dragged.
  void _applyEdgeResize({required bool horizontal, required bool positive,
      double dx = 0, double dy = 0}) {
    if (horizontal) {
      final delta = positive ? dx : -dx;
      final newW = (_initialW + delta).clamp(20.0, 4000.0);
      var newX = positive ? _initialX : _initialX + (_initialW - newW);
      if (_symmetric) newX = _initialX + (_initialW - newW) / 2;
      widget.onUpdate(_copyElementBox([newX, _initialY, newW, _initialH]));
    } else {
      final delta = positive ? dy : -dy;
      final newH = (_initialH + delta).clamp(20.0, 4000.0);
      var newY = positive ? _initialY : _initialY + (_initialH - newH);
      if (_symmetric) newY = _initialY + (_initialH - newH) / 2;
      widget.onUpdate(_copyElementBox([_initialX, newY, _initialW, newH]));
    }
  }

  Element _copyElementAnchors(double anchorX, double anchorY) {
    final e = widget.element;
    if (e is MediaElement) return e.copyWith(anchorX: anchorX, anchorY: anchorY);
    if (e is TextElement) return e.copyWith(anchorX: anchorX, anchorY: anchorY);
    if (e is ImageElement) return e.copyWith(anchorX: anchorX, anchorY: anchorY);
    if (e is ShapeElement) return e.copyWith(anchorX: anchorX, anchorY: anchorY);
    if (e is PenElement) return e.copyWith(anchorX: anchorX, anchorY: anchorY);
    if (e is GroupElement) return e.copyWith(anchorX: anchorX, anchorY: anchorY);
    return e;
  }

  Element _copyElementBox(List<double> newBox) {
    final e = widget.element;
    if (e is MediaElement) return e.copyWith(boundingBox: newBox);
    if (e is TextElement) return e.copyWith(boundingBox: newBox);
    if (e is ImageElement) return e.copyWith(boundingBox: newBox);
    if (e is ShapeElement) return e.copyWith(boundingBox: newBox);
    if (e is PenElement) return e.copyWith(boundingBox: newBox);
    if (e is GroupElement) return e.copyWith(boundingBox: newBox);
    return e;
  }

  Element _copyElementRotation(double newRotation) {
    final e = widget.element;
    if (e is MediaElement) return e.copyWith(rotation: newRotation);
    if (e is TextElement) return e.copyWith(rotation: newRotation);
    if (e is ImageElement) return e.copyWith(rotation: newRotation);
    if (e is ShapeElement) return e.copyWith(rotation: newRotation);
    if (e is PenElement) return e.copyWith(rotation: newRotation);
    if (e is GroupElement) return e.copyWith(rotation: newRotation);
    return e;
  }

  Element _copyElementCornerRadius(double newRadius) {
    final e = widget.element;
    if (e is MediaElement) return e.copyWith(cornerRadius: newRadius);
    if (e is TextElement) return e.copyWith(cornerRadius: newRadius);
    if (e is ImageElement) return e.copyWith(cornerRadius: newRadius);
    if (e is ShapeElement) return e.copyWith(cornerRadius: newRadius);
    if (e is PenElement) return e.copyWith(cornerRadius: newRadius);
    if (e is GroupElement) return e.copyWith(cornerRadius: newRadius);
    return e;
  }

  Widget _buildResizeHandle({
    required Alignment handlePosition,
    required Function(DragUpdateDetails) onPanUpdate,
    required double x,
    required double y,
    required double w,
    required double h,
    String tooltip = '',
  }) {
    final MouseCursor cursor = (handlePosition == Alignment.topLeft ||
            handlePosition == Alignment.bottomRight)
        ? SystemMouseCursors.resizeUpLeftDownRight
        : SystemMouseCursors.resizeUpRightDownLeft;

    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        cursor: cursor,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (details) {
            _dragStartPos = details.globalPosition;
            _initialX = x;
            _initialY = y;
            _initialW = w;
            _initialH = h;
          },
          onPanUpdate: onPanUpdate,
          onPanEnd: (_) => _dragStartPos = null,
          child: Container(
            width: 30,
            height: 30,
            color: Colors.transparent,
            alignment: Alignment.center,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.blueAccent, width: 2),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Single-axis resize grip placed on the middle of each side.
  Widget _buildEdgeHandle({
    required bool horizontal,
    required Function(DragUpdateDetails) onPanUpdate,
    required double x,
    required double y,
    required double w,
    required double h,
    String tooltip = '',
  }) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        cursor: horizontal
            ? SystemMouseCursors.resizeLeftRight
            : SystemMouseCursors.resizeUpDown,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (details) {
            _dragStartPos = details.globalPosition;
            _initialX = x;
            _initialY = y;
            _initialW = w;
            _initialH = h;
          },
          onPanUpdate: onPanUpdate,
          onPanEnd: (_) => _dragStartPos = null,
          child: Center(
            child: Container(
              width: horizontal ? 5 : 22,
              height: horizontal ? 22 : 5,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(color: Colors.blueAccent, width: 1.5),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCornerRadiusHandle({
    required double w,
    required double h,
    required double Function(double dx, double dy) calculateDelta,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.precise,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (details) {
          _dragStartPos = details.globalPosition;
          _initialCornerRadius = widget.element.cornerRadius;
        },
        onPanUpdate: (details) {
          if (_dragStartPos == null) return;
          final dx = details.globalPosition.dx - _dragStartPos!.dx;
          final dy = details.globalPosition.dy - _dragStartPos!.dy;
          final delta = calculateDelta(dx, dy);
          final maxRadius = math.min(w, h) / 2.0;
          final newRadius =
              (_initialCornerRadius + delta).clamp(0.0, maxRadius);
          widget.onUpdate(_copyElementCornerRadius(newRadius));
        },
        onPanEnd: (_) => _dragStartPos = null,
        child: Container(
          width: 20,
          height: 20,
          color: Colors.transparent,
          alignment: Alignment.center,
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.blueAccent, width: 2),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final box = _getBoundingBox(widget.element);
    final double x = box[0];
    final double y = box[1];
    // Degenerate extents would break Positioned and silently hide the
    // element; clamp so at least a hairline always renders.
    final double w = math.max(box[2], 0.5);
    final double h = math.max(box[3], 0.5);

    final double rotationAngle = widget.element.rotation * (math.pi / 180.0);
    const double pad = 40.0;
    final double anchorLeft = pad + widget.element.anchorX * w;
    final double anchorTop = pad + widget.element.anchorY * h;

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOutCubic,
      left: x - pad,
      top: y - pad,
      child: SizedBox(
        width: w + (pad * 2),
        height: h + (pad * 2),
        child: Transform.rotate(
          angle: rotationAngle,
          origin: Offset(anchorLeft, anchorTop),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Main Element Body
              Positioned(
                left: pad,
                top: pad,
                width: w,
                height: h,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onSelect,
                  onPanStart: (details) {
                    _dragStartPos = details.globalPosition;
                    _initialX = x;
                    _initialY = y;
                    widget.onSelect();
                    setState(() {
                      pressed = true;
                    });
                  },
                  onPanUpdate: (details) {
                    if (_dragStartPos == null) return;
                    final dx = details.globalPosition.dx - _dragStartPos!.dx;
                    final dy = details.globalPosition.dy - _dragStartPos!.dy;
                    widget.onUpdate(
                      _copyElementBox([_initialX + dx, _initialY + dy, w, h]),
                    );
                  },
                  onPanEnd: (_) {
                    _dragStartPos = null;
                    setState(() => pressed = false);
                  },
                  child: MouseRegion(
                    cursor: pressed
                        ? SystemMouseCursors.grabbing
                        : SystemMouseCursors.grab,
                    child: Container(
                      decoration: BoxDecoration(
                        border: _chromeVisible
                            ? Border.all(color: Ds.accent, width: 1.5)
                            : Border.all(color: Colors.transparent),
                        borderRadius:
                            BorderRadius.circular(_boundingClipRadius()),
                      ),
                      // Shapes round their own geometry; the bounding box
                      // must stay unclipped or triangle/star tips get cut.
                      child: ClipRRect(
                        borderRadius:
                            BorderRadius.circular(_boundingClipRadius()),
                        child: _buildInnerContent(widget.element),
                      ),
                    ),
                  ),
                ),
              ),

              if (_chromeVisible) ...[
                // Draggable anchor crosshair: sets the rotation pivot.
                Positioned(
                  left: anchorLeft - 11,
                  top: anchorTop - 11,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.move,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (details) {
                        _dragStartPos = details.globalPosition;
                        _initialAnchorX = widget.element.anchorX;
                        _initialAnchorY = widget.element.anchorY;
                      },
                      onPanUpdate: (details) {
                        if (_dragStartPos == null) return;
                        final dx =
                            details.globalPosition.dx - _dragStartPos!.dx;
                        final dy =
                            details.globalPosition.dy - _dragStartPos!.dy;
                        widget.onUpdate(_copyElementAnchors(
                          (_initialAnchorX + dx / math.max(w, 1)).clamp(0.0, 1.0),
                          (_initialAnchorY + dy / math.max(h, 1)).clamp(0.0, 1.0),
                        ));
                      },
                      onPanEnd: (_) => _dragStartPos = null,
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CustomPaint(
                          painter: _AnchorCrosshairPainter(),
                        ),
                      ),
                    ),
                  ),
                ),

                // Top Rotation Handle Knob
                Positioned(
                  top: pad - 35,
                  left: pad + (w / 2) - 15,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (details) {
                        _dragStartPos = details.globalPosition;
                        _initialRotation = widget.element.rotation;
                        final RenderBox? renderBox =
                            context.findRenderObject() as RenderBox?;
                        if (renderBox != null) {
                          _rotationCenter = renderBox.localToGlobal(
                              Offset(anchorLeft, anchorTop));
                          _startRotationAngle = math.atan2(
                            _dragStartPos!.dy - _rotationCenter!.dy,
                            _dragStartPos!.dx - _rotationCenter!.dx,
                          );
                        }
                      },
                      onPanUpdate: (details) {
                        if (_dragStartPos == null || _rotationCenter == null) return;
                        final currentAngle = math.atan2(
                          details.globalPosition.dy - _rotationCenter!.dy,
                          details.globalPosition.dx - _rotationCenter!.dx,
                        );
                        final deltaDegrees =
                            (currentAngle - _startRotationAngle) * (180.0 / math.pi);
                        final newRotation = (_initialRotation + deltaDegrees) % 360.0;
                        widget.onUpdate(_copyElementRotation(newRotation));
                      },
                      onPanEnd: (_) {
                        _dragStartPos = null;
                        _rotationCenter = null;
                      },
                      child: SizedBox(
                        width: 30,
                        height: 30,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: Colors.blueAccent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            Container(
                              width: 2,
                              height: 14,
                              color: Colors.blueAccent,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Inner Corner Radius Handles (4 Corners)
                if (widget.element is! TextElement) ...[
                  Positioned(
                    left: pad + math.max(12.0, widget.element.cornerRadius) - 10,
                    top: pad + math.max(12.0, widget.element.cornerRadius) - 10,
                    child: _buildCornerRadiusHandle(
                      w: w,
                      h: h,
                      calculateDelta: (dx, dy) => (dx + dy) / 2.0,
                    ),
                  ),
                  Positioned(
                    left: pad + w - math.max(12.0, widget.element.cornerRadius) - 10,
                    top: pad + math.max(12.0, widget.element.cornerRadius) - 10,
                    child: _buildCornerRadiusHandle(
                      w: w,
                      h: h,
                      calculateDelta: (dx, dy) => (-dx + dy) / 2.0,
                    ),
                  ),
                  Positioned(
                    left: pad + math.max(12.0, widget.element.cornerRadius) - 10,
                    top: pad + h - math.max(12.0, widget.element.cornerRadius) - 10,
                    child: _buildCornerRadiusHandle(
                      w: w,
                      h: h,
                      calculateDelta: (dx, dy) => (dx - dy) / 2.0,
                    ),
                  ),
                  Positioned(
                    left: pad + w - math.max(12.0, widget.element.cornerRadius) - 10,
                    top: pad + h - math.max(12.0, widget.element.cornerRadius) - 10,
                    child: _buildCornerRadiusHandle(
                      w: w,
                      h: h,
                      calculateDelta: (dx, dy) => (-dx - dy) / 2.0,
                    ),
                  ),

                ],
                // Corner Resize Handles
                // Top-Left
                Positioned(
                  left: pad - 15,
                  top: pad - 15,
                  child: _buildResizeHandle(
                    handlePosition: Alignment.topLeft,
                    tooltip:
                        'Resize · Shift keeps ratio · Alt from center',
                    onPanUpdate: (details) {
                      final dx = details.globalPosition.dx - _dragStartPos!.dx;
                      final dy = details.globalPosition.dy - _dragStartPos!.dy;
                      _applyCornerResize(const Alignment(-1, -1), dx, dy);
                    },
                    x: x,
                    y: y,
                    w: w,
                    h: h,
                  ),
                ),
                // Top-Right
                Positioned(
                  left: pad + w - 15,
                  top: pad - 15,
                  child: _buildResizeHandle(
                    handlePosition: Alignment.topRight,
                    tooltip:
                        'Resize · Shift keeps ratio · Alt from center',
                    onPanUpdate: (details) {
                      final dx = details.globalPosition.dx - _dragStartPos!.dx;
                      final dy = details.globalPosition.dy - _dragStartPos!.dy;
                      _applyCornerResize(const Alignment(1, -1), dx, dy);
                    },
                    x: x,
                    y: y,
                    w: w,
                    h: h,
                  ),
                ),
                // Bottom-Left
                Positioned(
                  left: pad - 15,
                  top: pad + h - 15,
                  child: _buildResizeHandle(
                    handlePosition: Alignment.bottomLeft,
                    tooltip:
                        'Resize · Shift keeps ratio · Alt from center',
                    onPanUpdate: (details) {
                      final dx = details.globalPosition.dx - _dragStartPos!.dx;
                      final dy = details.globalPosition.dy - _dragStartPos!.dy;
                      _applyCornerResize(const Alignment(-1, 1), dx, dy);
                    },
                    x: x,
                    y: y,
                    w: w,
                    h: h,
                  ),
                ),
                // Bottom-Right
                Positioned(
                  left: pad + w - 15,
                  top: pad + h - 15,
                  child: _buildResizeHandle(
                    handlePosition: Alignment.bottomRight,
                    tooltip:
                        'Resize · Shift keeps ratio · Alt from center',
                    onPanUpdate: (details) {
                      final dx = details.globalPosition.dx - _dragStartPos!.dx;
                      final dy = details.globalPosition.dy - _dragStartPos!.dy;
                      _applyCornerResize(const Alignment(1, 1), dx, dy);
                    },
                    x: x,
                    y: y,
                    w: w,
                    h: h,
                  ),
                ),

                 // Edge Resize Grips: single-axis sizing from any side
                 // Left
                 Positioned(
                   left: pad - 2,
                   top: pad + h / 2 - 11,
                   child: _buildEdgeHandle(
                     horizontal: true,
                     tooltip: 'Width · Alt from center',
                     onPanUpdate: (details) {
                       final dx = details.globalPosition.dx - _dragStartPos!.dx;
                       _applyEdgeResize(horizontal: true, positive: false, dx: dx);
                     },
                     x: x,
                     y: y,
                     w: w,
                     h: h,
                   ),
                 ),
                 // Right
                 Positioned(
                   left: pad + w - 3,
                   top: pad + h / 2 - 11,
                   child: _buildEdgeHandle(
                     horizontal: true,
                     tooltip: 'Width · Alt from center',
                     onPanUpdate: (details) {
                       final dx = details.globalPosition.dx - _dragStartPos!.dx;
                       _applyEdgeResize(horizontal: true, positive: true, dx: dx);
                     },
                     x: x,
                     y: y,
                     w: w,
                     h: h,
                   ),
                 ),
                 // Top
                 Positioned(
                   left: pad + w / 2 - 11,
                   top: pad - 2,
                   child: _buildEdgeHandle(
                     horizontal: false,
                     tooltip: 'Height · Alt from center',
                     onPanUpdate: (details) {
                       final dy = details.globalPosition.dy - _dragStartPos!.dy;
                       _applyEdgeResize(horizontal: false, positive: false, dy: dy);
                     },
                     x: x,
                     y: y,
                     w: w,
                     h: h,
                   ),
                 ),
                 // Bottom
                 Positioned(
                   left: pad + w / 2 - 11,
                   top: pad + h - 3,
                   child: _buildEdgeHandle(
                     horizontal: false,
                     tooltip: 'Height · Alt from center',
                     onPanUpdate: (details) {
                       final dy = details.globalPosition.dy - _dragStartPos!.dy;
                       _applyEdgeResize(horizontal: false, positive: true, dy: dy);
                     },
                     x: x,
                     y: y,
                     w: w,
                     h: h,
                   ),
                 ),
               ],
            ],
          ),
        ),
      ),
    );
  }

  List<double> _getBoundingBox(Element element) {
    if (element is TextElement) return element.boundingBox;
    if (element is ImageElement) return element.boundingBox;
    if (element is ShapeElement) return element.boundingBox;
    if (element is PenElement) return element.boundingBox;
    return [0, 0, 100, 100];
  }

  Color _parseHexColor(String hex) {
    final cleanHex = hex.replaceAll('#', '');
    final intVal = int.tryParse(cleanHex, radix: 16) ?? 0x2196F3;
    return Color(0xFF000000 | intVal);
  }

  Widget _brokenImagePlaceholder(
    BuildContext context,
    Object error,
    StackTrace? stackTrace,
  ) {
    return Container(
      color: Colors.grey.shade800,
      child: const Center(
        child: Icon(Icons.broken_image, color: Colors.white54),
      ),
    );
  }

  double _boundingClipRadius() {
    if (widget.element is ShapeElement) return 0;
    return widget.element.cornerRadius;
  }

  Widget _buildInnerContent(Element element) {
    return Opacity(
      opacity: element.opacity.clamp(0.0, 1.0),
      child: _buildRawContent(element),
    );
  }

  Widget _buildRawContent(Element element) {
    if (element is TextElement) {
      return _EditableTextContent(
        element: element,
        onSelect: widget.onSelect,
        onTextSaved: (newText) {
          widget.onUpdate(element.copyWith(text: newText));
        },
      );
    } else if (element is MediaElement) {
      return _MediaEditorView(element: element);
    } else if (element is ImageElement) {
      // Empty URL means the frame has no image yet: render the stand-in.
      if (element.imageUrl.isEmpty) return const ImagePlaceholderView();
      switch (element.imageSource) {
        case ImageSource.file:
          return Image.file(
            File(element.imageUrl),
            fit: BoxFit.fill,
            errorBuilder: _brokenImagePlaceholder,
          );
        case ImageSource.network:
          return Image.network(
            element.imageUrl,
            fit: BoxFit.fill,
            errorBuilder: _brokenImagePlaceholder,
          );
      }
    } else if (element is ShapeElement) {
      return CustomPaint(
        size: Size.infinite,
        painter: ShapePainter(
          shapeType: element.shapeType,
          fillColor: _parseHexColor(element.fillColorHex),
          strokeColor: element.strokeColorHex != null
              ? _parseHexColor(element.strokeColorHex!)
              : null,
          strokeWidth: element.strokeWidth,
          cornerRadius: element.cornerRadius,
          flipX: element.boundingBox[2] < 0,
          flipY: element.boundingBox[3] < 0,
        ),
      );
    } else if (element is PenElement) {
      return CustomPaint(
        size: Size.infinite,
        painter: PenPainter.forElement(element),
      );
    } else if (element is GroupElement) {
      return Stack(
        clipBehavior: Clip.none,
        children: element.elements.map((childElement) {
          final relX = childElement.boundingBox[0] - element.boundingBox[0];
          final relY = childElement.boundingBox[1] - element.boundingBox[1];
          return Positioned(
            left: relX,
            top: relY,
            width: childElement.boundingBox[2],
            height: childElement.boundingBox[3],
            child: _buildInnerContent(childElement),
          );
        }).toList(),
      );
    }
    return const SizedBox.shrink();
  }
}

class _AnchorCrosshairPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = Colors.orangeAccent
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, 6, paint);
    canvas.drawLine(Offset(center.dx - 10, center.dy),
        Offset(center.dx - 4, center.dy), paint);
    canvas.drawLine(Offset(center.dx + 4, center.dy),
        Offset(center.dx + 10, center.dy), paint);
    canvas.drawLine(Offset(center.dx, center.dy - 10),
        Offset(center.dx, center.dy - 4), paint);
    canvas.drawLine(Offset(center.dx, center.dy + 4),
        Offset(center.dx, center.dy + 10), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Editor-side media rendering: paused video frame / audio bar, gesture-free
/// so the canvas owns selection and dragging.
class _MediaEditorView extends StatelessWidget {
  final MediaElement element;

  const _MediaEditorView({required this.element});

  @override
  Widget build(BuildContext context) {
    final bool isVideo = element.type == ElementType.video;
    if (element.mediaUrl.isEmpty) {
      return Container(
        color: const Color(0xFF202024),
        alignment: Alignment.center,
        child: Icon(isVideo ? Icons.videocam_outlined : Icons.audiotrack_rounded,
            size: 22, color: Colors.white38),
      );
    }
    return ElementContentView(element: element);
  }
}

class _EditableTextContent extends StatefulWidget {
  final TextElement element;
  final VoidCallback onSelect;
  final ValueChanged<String> onTextSaved;

  const _EditableTextContent({
    required this.element,
    required this.onSelect,
    required this.onTextSaved,
  });

  @override
  State<_EditableTextContent> createState() => _EditableTextContentState();
}

class _EditableTextContentState extends State<_EditableTextContent> {
  bool _isEditing = false;
  late TextEditingController _controller;
  late FocusNode _focusNode;
  DateTime? _lastTapTime;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.element.text);
    _focusNode = FocusNode();
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus && _isEditing) {
        _saveText();
      }
    });

    // Auto-edit if spawned with default "New Text"
    if (widget.element.text == 'New Text') {
      _isEditing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _focusNode.requestFocus();
        _controller.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _controller.text.length,
        );
      });
    }
  }

  @override
  void didUpdateWidget(covariant _EditableTextContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEditing && oldWidget.element.text != widget.element.text) {
      _controller.text = widget.element.text;
    }
  }

  void _saveText() {
    if (_isEditing) {
      setState(() => _isEditing = false);
      widget.onTextSaved(_controller.text);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextElement element = widget.element;
    final TextLayoutResolution resolved = resolveTextLayout(element);
    final TextStyle textStyle = resolved.style;
    final StrutStyle strutStyle = resolved.strutStyle;
    final TextAlign textAlign = resolved.textAlign;

    if (_isEditing) {
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): _saveText,
          const SingleActivator(LogicalKeyboardKey.enter, control: true):
              _saveText,
          const SingleActivator(LogicalKeyboardKey.enter, meta: true):
              _saveText,
          const SingleActivator(LogicalKeyboardKey.numpadEnter, control: true):
              _saveText,
          const SingleActivator(LogicalKeyboardKey.numpadEnter, meta: true):
              _saveText,
        },
        child: TextField(
          controller: _controller,
          focusNode: _focusNode,
          autofocus: true,
          maxLines: null,
          style: textStyle,
          strutStyle: strutStyle,
          textAlign: textAlign,
          cursorColor: Colors.blueAccent,
          cursorWidth: 1.5,
          decoration: const InputDecoration(
            border: InputBorder.none,
            isDense: true,
            contentPadding: EdgeInsets.zero,
          ),
          onSubmitted: (_) => _saveText(),
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        widget.onSelect(); // INSTANT SELECTION (0ms delay!)
        final now = DateTime.now();
        if (_lastTapTime != null &&
            now.difference(_lastTapTime!) < const Duration(milliseconds: 300)) {
          setState(() => _isEditing = true);
          _focusNode.requestFocus();
        }
        _lastTapTime = now;
      },
      child: SizedBox.expand(
        child: Align(
          alignment: resolved.boxAlignment,
          child: element.text.isEmpty
              ? CustomPaint(
                  painter: DashedRectPainter(color: Colors.white30),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Text(
                      'Add text',
                      style: textStyle.copyWith(color: Colors.white30),
                      strutStyle: strutStyle,
                      textAlign: textAlign,
                    ),
                  ),
                )
              : Text(
                  element.text,
                  style: textStyle,
                  strutStyle: strutStyle,
                  textAlign: textAlign,
                ),
        ),
      ),
     );
   }
}
