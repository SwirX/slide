import 'package:flutter/material.dart' hide Element;
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/components/color_field.dart';
import 'package:slide/ui/components/inspector/text_typography_section.dart';

class PropertyInspector extends StatelessWidget {
  final Element? selectedElement;
  final ValueChanged<Element> onUpdate;
  final void Function(bool isStroke)? onStartCanvasColorPick;
  final VoidCallback? onPickLocalImage;
  final VoidCallback? onMinimize;
  final VoidCallback? onBringToFront;
  final VoidCallback? onSendToBack;
  final VoidCallback? onBringForward;
  final VoidCallback? onSendBackward;

  const PropertyInspector({
    super.key,
    required this.selectedElement,
    required this.onUpdate,
    this.onStartCanvasColorPick,
    this.onPickLocalImage,
    this.onMinimize,
    this.onBringToFront,
    this.onSendToBack,
    this.onBringForward,
    this.onSendBackward,
  });

  Element _copyBox(Element element, List<double> box) {
    if (element is TextElement) return element.copyWith(boundingBox: box);
    if (element is ImageElement) return element.copyWith(boundingBox: box);
    if (element is ShapeElement) return element.copyWith(boundingBox: box);
    return element;
  }

  Element _copyRotation(Element element, double rot) {
    if (element is TextElement) return element.copyWith(rotation: rot);
    if (element is ImageElement) return element.copyWith(rotation: rot);
    if (element is ShapeElement) return element.copyWith(rotation: rot);
    return element;
  }

  Element _copyCornerRadius(Element element, double radius) {
    if (element is TextElement) return element.copyWith(cornerRadius: radius);
    if (element is ImageElement) return element.copyWith(cornerRadius: radius);
    if (element is ShapeElement) return element.copyWith(cornerRadius: radius);
    if (element is GroupElement) return element.copyWith(cornerRadius: radius);
    return element;
  }

  Element _copyOpacity(Element element, double opacity) {
    if (element is TextElement) return element.copyWith(opacity: opacity);
    if (element is ImageElement) return element.copyWith(opacity: opacity);
    if (element is ShapeElement) return element.copyWith(opacity: opacity);
    if (element is GroupElement) return element.copyWith(opacity: opacity);
    return element;
  }

  Element _copyFillColor(Element element, String hex) {
    if (element is TextElement) return element.copyWith(fillColorHex: hex);
    if (element is ImageElement) return element.copyWith(fillColorHex: hex);
    if (element is ShapeElement) return element.copyWith(fillColorHex: hex);
    if (element is GroupElement) return element.copyWith(fillColorHex: hex);
    return element;
  }

  Element _copyStroke(Element element, double width, String? colorHex) {
    if (element is TextElement) return element.copyWith(strokeWidth: width, strokeColorHex: colorHex);
    if (element is ImageElement) return element.copyWith(strokeWidth: width, strokeColorHex: colorHex);
    if (element is ShapeElement) return element.copyWith(strokeWidth: width, strokeColorHex: colorHex);
    if (element is GroupElement) return element.copyWith(strokeWidth: width, strokeColorHex: colorHex);
    return element;
  }

  List<double> _getBox(Element element) {
    if (element is TextElement) return element.boundingBox;
    if (element is ImageElement) return element.boundingBox;
    if (element is ShapeElement) return element.boundingBox;
    return [0, 0, 100, 100];
  }

  @override
  Widget build(BuildContext context) {
    if (selectedElement == null) {
      return Container(
        width: 220,
        color: Colors.grey[850],
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Properties',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                if (onMinimize != null)
                  IconButton(
                    icon: const Icon(Icons.chevron_right, color: Colors.grey),
                    tooltip: 'Minimize Properties',
                    onPressed: onMinimize,
                  ),
              ],
            ),
            const Expanded(
              child: Center(
                child: Text(
                  'No Element Selected',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final element = selectedElement!;
    final box = _getBox(element);
    final double x = box[0];
    final double y = box[1];
    final double w = box[2];
    final double h = box[3];

    return Container(
      width: 220,
      color: Colors.grey[850],
      padding: const EdgeInsets.all(12),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Properties',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                if (onMinimize != null)
                  IconButton(
                    icon: const Icon(Icons.chevron_right, color: Colors.grey),
                    tooltip: 'Minimize Properties',
                    onPressed: onMinimize,
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Geometry - X, Y
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('X', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      TextFormField(
                        key: ValueKey('x_${element.id}_${x.round()}'),
                        initialValue: x.round().toString(),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(isDense: true),
                        onFieldSubmitted: (val) {
                          final double? newX = double.tryParse(val);
                          if (newX != null) {
                            onUpdate(_copyBox(element, [newX, y, w, h]));
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Y', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      TextFormField(
                        key: ValueKey('y_${element.id}_${y.round()}'),
                        initialValue: y.round().toString(),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(isDense: true),
                        onFieldSubmitted: (val) {
                          final double? newY = double.tryParse(val);
                          if (newY != null) {
                            onUpdate(_copyBox(element, [x, newY, w, h]));
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Geometry - W, H
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Width', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      TextFormField(
                        key: ValueKey('w_${element.id}_${w.round()}'),
                        initialValue: w.round().toString(),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(isDense: true),
                        onFieldSubmitted: (val) {
                          final double? newW = double.tryParse(val);
                          if (newW != null && newW > 10) {
                            onUpdate(_copyBox(element, [x, y, newW, h]));
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Height', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      TextFormField(
                        key: ValueKey('h_${element.id}_${h.round()}'),
                        initialValue: h.round().toString(),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(isDense: true),
                        onFieldSubmitted: (val) {
                          final double? newH = double.tryParse(val);
                          if (newH != null && newH > 10) {
                            onUpdate(_copyBox(element, [x, y, w, newH]));
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Rotation
            Text(
              'Rotation: ${element.rotation.round()}°',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            Slider(
              value: element.rotation.clamp(0.0, 360.0),
              min: 0,
              max: 360,
              onChanged: (val) {
                onUpdate(_copyRotation(element, val));
              },
            ),

            // Corner Radius
            Text(
              'Corner Radius: ${element.cornerRadius.round()}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            Slider(
              value: element.cornerRadius.clamp(0.0, 100.0),
              min: 0,
              max: 100,
              onChanged: (val) {
                onUpdate(_copyCornerRadius(element, val));
              },
            ),

            // Opacity
            Text(
              'Opacity: ${(element.opacity * 100).round()}%',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            Slider(
              value: element.opacity.clamp(0.0, 1.0),
              min: 0.0,
              max: 1.0,
              onChanged: (val) {
                onUpdate(_copyOpacity(element, val));
              },
            ),

            // Fill Color
            const Text(
              'Fill',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 6),
            ColorField(
              colorHex: element.fillColorHex,
              onChanged: (hex) => onUpdate(_copyFillColor(element, hex)),
              onPickFromCanvas:
                  onStartCanvasColorPick == null ? null : () => onStartCanvasColorPick!(false),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                '#2196F3',
                '#4CAF50',
                '#E91E63',
                '#FF9800',
                '#9C27B0',
                '#00BCD4',
                '#FFEB3B',
                '#FFFFFF',
                '#000000',
              ].map((hex) {
                return GestureDetector(
                  onTap: () => onUpdate(_copyFillColor(element, hex)),
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: parseHexColor(hex),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: element.fillColorHex.toUpperCase() == hex.toUpperCase()
                            ? Colors.blueAccent
                            : Colors.white24,
                        width: element.fillColorHex.toUpperCase() == hex.toUpperCase() ? 2 : 1,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 12),

            // Stroke
            const Text(
              'Stroke',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Slider(
                    value: element.strokeWidth.clamp(0.0, 20.0),
                    min: 0,
                    max: 20,
                    onChanged: (val) {
                      onUpdate(_copyStroke(element, val, element.strokeColorHex));
                    },
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 96,
                  child: ColorField(
                    compact: true,
                    colorHex: element.strokeColorHex ?? '#FFFFFF',
                    onChanged: (hex) =>
                        onUpdate(_copyStroke(element, element.strokeWidth, hex)),
                    onPickFromCanvas:
                        onStartCanvasColorPick == null ? null : () => onStartCanvasColorPick!(true),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),
            const Text('Layer Order', style: TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                IconButton(
                  icon: const Icon(Icons.flip_to_front, size: 20),
                  tooltip: 'Bring to Front',
                  onPressed: onBringToFront,
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_upward, size: 20),
                  tooltip: 'Bring Forward',
                  onPressed: onBringForward,
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_downward, size: 20),
                  tooltip: 'Send Backward',
                  onPressed: onSendBackward,
                ),
                IconButton(
                  icon: const Icon(Icons.flip_to_back, size: 20),
                  tooltip: 'Send to Back',
                  onPressed: onSendToBack,
                ),
              ],
            ),

            const Divider(height: 24),

            // Specific Element Types
            if (element is TextElement) ...[
              const Text('Text', style: TextStyle(fontSize: 12, color: Colors.grey)),
              TextFormField(
                key: ValueKey('text_${element.id}_${element.text}'),
                initialValue: element.text,
                decoration: const InputDecoration(isDense: true),
                onFieldSubmitted: (val) {
                  onUpdate(element.copyWith(text: val));
                },
              ),
              const SizedBox(height: 12),
              TextTypographySection(
                element: element,
                onUpdate: onUpdate,
              ),
            ] else if (element is ImageElement) ...[
              const Text('Source', style: TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 6),
              SegmentedButton<ImageSource>(
                segments: const [
                  ButtonSegment(value: ImageSource.placeholder, icon: Icon(Icons.crop_square, size: 16), tooltip: 'Empty frame'),
                  ButtonSegment(value: ImageSource.file, icon: Icon(Icons.folder_open, size: 16), tooltip: 'Local file'),
                  ButtonSegment(value: ImageSource.network, icon: Icon(Icons.link, size: 16), tooltip: 'URL'),
                ],
                selected: {element.imageSource},
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  side: BorderSide(color: Colors.white24),
                ),
                onSelectionChanged: (selection) {
                  final source = selection.first;
                  if (source == ImageSource.file) {
                    onPickLocalImage?.call();
                  } else {
                    onUpdate(element.copyWith(
                      imageSource: source,
                      imageUrl: source == ImageSource.placeholder ? '' : element.imageUrl,
                    ));
                  }
                },
              ),
              if (element.imageSource == ImageSource.network) ...[
                const SizedBox(height: 8),
                TextFormField(
                  key: ValueKey('img_${element.id}_${element.imageUrl}'),
                  initialValue: element.imageUrl,
                  decoration: const InputDecoration(isDense: true, labelText: 'Image URL'),
                  onFieldSubmitted: (val) {
                    onUpdate(element.copyWith(imageUrl: val));
                  },
                ),
              ],
            ] else if (element is ShapeElement) ...[
              const Text('Shape Type', style: TextStyle(fontSize: 12, color: Colors.grey)),
              DropdownButton<String>(
                value: ['rectangle', 'circle', 'triangle', 'star', 'line', 'arrow'].contains(element.shapeType)
                    ? element.shapeType
                    : 'rectangle',
                isExpanded: true,
                items: const [
                  DropdownMenuItem(value: 'rectangle', child: Text('Rectangle')),
                  DropdownMenuItem(value: 'circle', child: Text('Circle')),
                  DropdownMenuItem(value: 'triangle', child: Text('Triangle')),
                  DropdownMenuItem(value: 'star', child: Text('Star')),
                  DropdownMenuItem(value: 'line', child: Text('Line')),
                  DropdownMenuItem(value: 'arrow', child: Text('Arrow')),
                ],
                onChanged: (val) {
                  if (val != null) {
                    onUpdate(element.copyWith(shapeType: val));
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
