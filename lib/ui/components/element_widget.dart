import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/services.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/components/dashed_rect.dart';

class ElementWidget extends StatefulWidget {
  final Element element;
  final bool isSelected;
  final VoidCallback onSelect;
  final ValueChanged<Element> onUpdate;

  const ElementWidget({
    super.key,
    required this.element,
    required this.isSelected,
    required this.onSelect,
    required this.onUpdate,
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
  Offset? _rotationCenter;
  double _startRotationAngle = 0;
  bool pressed = false;

  Element _copyElementBox(List<double> newBox) {
    final e = widget.element;
    if (e is TextElement) return e.copyWith(boundingBox: newBox);
    if (e is ImageElement) return e.copyWith(boundingBox: newBox);
    if (e is ShapeElement) return e.copyWith(boundingBox: newBox);
    if (e is GroupElement) return e.copyWith(boundingBox: newBox);
    return e;
  }

  Element _copyElementRotation(double newRotation) {
    final e = widget.element;
    if (e is TextElement) return e.copyWith(rotation: newRotation);
    if (e is ImageElement) return e.copyWith(rotation: newRotation);
    if (e is ShapeElement) return e.copyWith(rotation: newRotation);
    if (e is GroupElement) return e.copyWith(rotation: newRotation);
    return e;
  }

  Element _copyElementCornerRadius(double newRadius) {
    final e = widget.element;
    if (e is TextElement) return e.copyWith(cornerRadius: newRadius);
    if (e is ImageElement) return e.copyWith(cornerRadius: newRadius);
    if (e is ShapeElement) return e.copyWith(cornerRadius: newRadius);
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
  }) {
    final MouseCursor cursor = (handlePosition == Alignment.topLeft ||
            handlePosition == Alignment.bottomRight)
        ? SystemMouseCursors.resizeUpLeftDownRight
        : SystemMouseCursors.resizeUpRightDownLeft;

    return MouseRegion(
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
    final double w = box[2];
    final double h = box[3];

    final double rotationAngle = widget.element.rotation * (math.pi / 180.0);
    const double pad = 40.0;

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
                        border: widget.isSelected
                            ? Border.all(color: Colors.blueAccent, width: 2.0)
                            : Border.all(color: Colors.transparent),
                        borderRadius: BorderRadius.circular(
                          widget.element.cornerRadius,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(
                          widget.element.cornerRadius,
                        ),
                        child: _buildInnerContent(widget.element),
                      ),
                    ),
                  ),
                ),
              ),

              if (widget.isSelected) ...[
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
                          _rotationCenter =
                              renderBox.localToGlobal(Offset(pad + w / 2, pad + h / 2));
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

                // Corner Resize Handles
                // Top-Left
                Positioned(
                  left: pad - 15,
                  top: pad - 15,
                  child: _buildResizeHandle(
                    handlePosition: Alignment.topLeft,
                    onPanUpdate: (details) {
                      final dx = details.globalPosition.dx - _dragStartPos!.dx;
                      final dy = details.globalPosition.dy - _dragStartPos!.dy;

                      final newW = (_initialW - dx).clamp(30.0, 2000.0);
                      final newH = (_initialH - dy).clamp(30.0, 2000.0);
                      final newX = _initialX + (_initialW - newW);
                      final newY = _initialY + (_initialH - newH);

                      widget.onUpdate(_copyElementBox([newX, newY, newW, newH]));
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
                    onPanUpdate: (details) {
                      final dx = details.globalPosition.dx - _dragStartPos!.dx;
                      final dy = details.globalPosition.dy - _dragStartPos!.dy;

                      final newW = (_initialW + dx).clamp(30.0, 2000.0);
                      final newH = (_initialH - dy).clamp(30.0, 2000.0);
                      final newY = _initialY + (_initialH - newH);

                      widget.onUpdate(
                        _copyElementBox([_initialX, newY, newW, newH]),
                      );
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
                    onPanUpdate: (details) {
                      final dx = details.globalPosition.dx - _dragStartPos!.dx;
                      final dy = details.globalPosition.dy - _dragStartPos!.dy;

                      final newW = (_initialW - dx).clamp(30.0, 2000.0);
                      final newH = (_initialH + dy).clamp(30.0, 2000.0);
                      final newX = _initialX + (_initialW - newW);

                      widget.onUpdate(
                        _copyElementBox([newX, _initialY, newW, newH]),
                      );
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
                    onPanUpdate: (details) {
                      final dx = details.globalPosition.dx - _dragStartPos!.dx;
                      final dy = details.globalPosition.dy - _dragStartPos!.dy;

                      final newW = (_initialW + dx).clamp(30.0, 2000.0);
                      final newH = (_initialH + dy).clamp(30.0, 2000.0);

                      widget.onUpdate(
                        _copyElementBox([_initialX, _initialY, newW, newH]),
                      );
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
    } else if (element is ImageElement) {
      final Widget image = element.imageSource == ImageSource.file
          ? Image.file(
              File(element.imageUrl),
              fit: BoxFit.fill,
              errorBuilder: _brokenImagePlaceholder,
            )
          : Image.network(
              element.imageUrl,
              fit: BoxFit.fill,
              errorBuilder: _brokenImagePlaceholder,
            );
      return image;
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
        ),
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

class ShapePainter extends CustomPainter {
  final String shapeType;
  final Color fillColor;
  final Color? strokeColor;
  final double strokeWidth;
  final double cornerRadius;

  ShapePainter({
    required this.shapeType,
    required this.fillColor,
    this.strokeColor,
    this.strokeWidth = 2.0,
    this.cornerRadius = 0.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;

    final path = Path();
    final type = shapeType.toLowerCase();

    if (type == 'circle') {
      path.addOval(Rect.fromLTWH(0, 0, size.width, size.height));
    } else if (type == 'triangle') {
      path.moveTo(size.width / 2, 0);
      path.lineTo(size.width, size.height);
      path.lineTo(0, size.height);
      path.close();
    } else if (type == 'star') {
      final double cx = size.width / 2;
      final double cy = size.height / 2;
      final double outerRadius = math.min(size.width, size.height) / 2;
      final double innerRadius = outerRadius * 0.4;
      const int points = 5;

      for (int i = 0; i < points * 2; i++) {
        final double radius = i.isEven ? outerRadius : innerRadius;
        final double angle = (i * math.pi / points) - (math.pi / 2);
        final double x = cx + radius * math.cos(angle);
        final double y = cy + radius * math.sin(angle);

        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
    } else {
      path.addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height),
        Radius.circular(cornerRadius),
      ));
    }

    canvas.drawPath(path, fillPaint);

    if (strokeColor != null && strokeWidth > 0) {
      final strokePaint = Paint()
        ..color = strokeColor!
        ..strokeWidth = strokeWidth
        ..style = PaintingStyle.stroke;
      canvas.drawPath(path, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant ShapePainter oldDelegate) {
    return oldDelegate.shapeType != shapeType ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.strokeColor != strokeColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.cornerRadius != cornerRadius;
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
    final double fontSize = element.fontSize.toDouble();
    final TextStyle textStyle = TextStyle(
      fontSize: fontSize,
      height: 1.2,
      color: Colors.white,
      fontFamily: element.fontFamily,
      fontWeight: FontWeight.values.firstWhere(
        (weight) => weight.value == element.fontWeightValue,
        orElse: () => FontWeight.w400,
      ),
      fontStyle: element.isItalic ? FontStyle.italic : FontStyle.normal,
      decoration: _textDecoration(),
      decorationColor: Colors.white,
      decorationThickness: 1.4,
    );
    final StrutStyle strutStyle = StrutStyle(
      fontSize: fontSize,
      height: 1.2,
      forceStrutHeight: true,
      fontFamily: element.fontFamily,
      fontWeight: textStyle.fontWeight,
      fontStyle: textStyle.fontStyle,
    );
    final TextAlign textAlign = _resolveHorizontalAlignment();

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
          alignment: _resolveBoxAlignment(),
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

  TextDecoration _textDecoration() {
    final List<TextDecoration> decorations = [
      if (widget.element.isUnderline) TextDecoration.underline,
      if (widget.element.isStrikethrough) TextDecoration.lineThrough,
    ];
    return TextDecoration.combine(decorations);
  }

  TextAlign _resolveHorizontalAlignment() {
    switch (widget.element.horizontalAlignment) {
      case 'center':
        return TextAlign.center;
      case 'right':
        return TextAlign.right;
      default:
        return TextAlign.left;
    }
  }

  Alignment _resolveBoxAlignment() {
    final double horizontal = switch (widget.element.horizontalAlignment) {
      'center' => 0.0,
      'right' => 1.0,
      _ => -1.0,
    };
    final double vertical = switch (widget.element.verticalAlignment) {
      'center' => 0.0,
      'bottom' => 1.0,
      _ => -1.0,
    };
    return Alignment(horizontal, vertical);
  }
}
