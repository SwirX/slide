import 'package:flutter/material.dart' hide Element;
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/text_element.dart';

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
  bool pressed = false;

  // Helper to update boundingBox on any concrete element using copyWith
  Element _copyElementBox(List<double> newBox) {
    final e = widget.element;
    if (e is TextElement) return e.copyWith(boundingBox: newBox);
    if (e is ImageElement) return e.copyWith(boundingBox: newBox);
    if (e is ShapeElement) return e.copyWith(boundingBox: newBox);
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
        behavior: HitTestBehavior.opaque, // Catch hits across full 30x30 area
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
          width: 30, // Large 30px clickable hit zone
          height: 30,
          color: Colors.transparent, // Invisible hit padding
          alignment: Alignment.center, // Centered visual dot
          child: Container(
            width: 10, // Small 10px visual handle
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

  @override
  Widget build(BuildContext context) {
    final box = _getBoundingBox(widget.element);
    final double x = box[0];
    final double y = box[1];
    final double w = box[2];
    final double h = box[3];

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOutCubic,
      left: x,
      top: y,
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: widget.isSelected
              ? Border.all(color: Colors.blueAccent, width: 2.0)
              : Border.all(color: Colors.transparent),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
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
                  child: _buildInnerContent(widget.element),
                ),
              ),
            ),
              if (widget.isSelected) ...[
                // Top-Left
                Positioned(
                  left: -15,
                  top: -15,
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
                  right: -15,
                  top: -15,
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
                  left: -15,
                  bottom: -15,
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
                  right: -15,
                  bottom: -15,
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
    );
  }

  List<double> _getBoundingBox(Element element) {
    if (element is TextElement) return element.boundingBox;
    if (element is ImageElement) return element.boundingBox;
    if (element is ShapeElement) return element.boundingBox;
    return [0, 0, 100, 100];
  }

  // Render content based on element type
  Widget _buildInnerContent(Element element) {
    if (element is TextElement) {
      return _EditableTextContent(
        element: element,
        onTextSaved: (newText) {
          widget.onUpdate(element.copyWith(text: newText));
        },
      );
    } else if (element is ImageElement) {
      return Image.network(
        element.imageUrl,
        fit: BoxFit.fill,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: Colors.grey.shade800,
            child: const Center(
              child: Icon(Icons.broken_image, color: Colors.white54),
            ),
          );
        },
      );
    } else if (element is ShapeElement) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.blue,
          borderRadius: BorderRadius.circular(4),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

class _EditableTextContent extends StatefulWidget {
  final TextElement element;
  final ValueChanged<String> onTextSaved;

  const _EditableTextContent({
    required this.element,
    required this.onTextSaved,
  });

  @override
  State<_EditableTextContent> createState() => _EditableTextContentState();
}

class _EditableTextContentState extends State<_EditableTextContent> {
  bool _isEditing = false;
  late TextEditingController _controller;
  late FocusNode _focusNode;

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
    if (_isEditing) {
      return TextField(
        controller: _controller,
        focusNode: _focusNode,
        autofocus: true,
        maxLines: null,
        style: TextStyle(
          fontSize: widget.element.fontSize.toDouble(),
          color: Colors.white,
        ),
        decoration: const InputDecoration(
          border: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.zero,
        ),
        onSubmitted: (_) => _saveText(),
      );
    }

    return GestureDetector(
      onDoubleTap: () {
        setState(() => _isEditing = true);
        _focusNode.requestFocus();
      },
      child: Text(
        widget.element.text,
        style: TextStyle(
          fontSize: widget.element.fontSize.toDouble(),
          color: Colors.white,
        ),
      ),
    );
  }
}
