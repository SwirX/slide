import 'package:flutter/material.dart' hide Element;
import 'package:slide/app/app.dart';
import 'package:slide/core/utils/hex_color.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/ui/components/color_field.dart';
import 'package:slide/ui/components/inspector/text_typography_section.dart';
import 'package:slide/ui/components/inspector/widgets.dart';
import 'package:slide/ui/painters/shape_painter.dart';

enum InspectorTab { design, text, arrange, slide }

class PropertyInspector extends StatefulWidget {
  final Element? selectedElement;
  final int selectionCount;

  /// Extra action pinned to the bottom of the tab rail (e.g. layers switch).
  final Widget? railFooter;

  /// Alternate panel body shown from the rail; typically the layers list.
  final Widget? layersPanel;
  final Widget? animationsPanel;

  /// How many elements are selected; drives smart tab switching.
  final ValueChanged<Element> onUpdate;
  final void Function(bool isStroke)? onStartCanvasColorPick;
  final VoidCallback? onPickLocalImage;
  final VoidCallback? onMinimize;
  final VoidCallback? onBringToFront;
  final VoidCallback? onSendToBack;
  final VoidCallback? onBringForward;
  final VoidCallback? onSendBackward;
  final VoidCallback? onDeleteSelected;
  final ValueChanged<String>? onSlideBackgroundChanged;

  const PropertyInspector({
    super.key,
    required this.selectedElement,
    this.selectionCount = 0,
    this.railFooter,
    this.layersPanel,
    this.animationsPanel,
    required this.onUpdate,
    this.onStartCanvasColorPick,
    this.onPickLocalImage,
    this.onMinimize,
    this.onBringToFront,
    this.onSendToBack,
    this.onBringForward,
    this.onSendBackward,
    this.onDeleteSelected,
    this.onSlideBackgroundChanged,
  });

  @override
  State<PropertyInspector> createState() => _PropertyInspectorState();
}

class _PropertyInspectorState extends State<PropertyInspector> {
  InspectorTab _tab = InspectorTab.slide;
  int _lastSelectionCount = -1;
  bool _manualTabLock = false;
  bool _layersActive = false;
  bool _animationsActive = false;

  @override
  void didUpdateWidget(covariant PropertyInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    // User-aware switching: jump to the relevant section for what was just
    // selected.
    final element = widget.selectedElement;
    final count = widget.selectionCount;
    final countChanged = count != _lastSelectionCount;
    _lastSelectionCount = count;
    final idChanged = element?.id != oldWidget.selectedElement?.id;

    // Smart section switching fires while the user has not pinned a tab by
    // hand: nothing picked shows slide options, multi-selection lands on
    // arrange, a single pick opens design or text.
    if ((countChanged || (!countChanged && !_manualTabLock && idChanged)) &&
        (element != null || count == 0)) {
      setState(() {
        if (count == 0) {
          _tab = InspectorTab.slide;
        } else if (count > 1) {
          _tab = InspectorTab.arrange;
        } else if (element is TextElement) {
          _tab = InspectorTab.text;
        } else {
          _tab = InspectorTab.design;
        }
        if (_layersActive && count > 0) _layersActive = false;
      });
    }
  }

  Element _copyRotation(Element element, double rot) =>
      _with(element, rotation: rot);

  Element _copyCornerRadius(Element element, double radius) =>
      _with(element, cornerRadius: radius);

  Element _copyOpacity(Element element, double opacity) =>
      _with(element, opacity: opacity);

  Element _copyFillColor(Element element, String hex) =>
      _with(element, fillColorHex: hex);

  Element _copyStroke(Element element, double width, String? colorHex) =>
      _with(element, strokeWidth: width, strokeColorHex: colorHex);

  Element _copyAnchors(Element element, double ax, double ay) =>
      _with(element, anchorX: ax, anchorY: ay);

  /// Generic field-copy helper using each model's own copyWith.
  Element _with(
    Element element, {
    List<double>? boundingBox,
    double? rotation,
    double? cornerRadius,
    double? opacity,
    String? fillColorHex,
    String? strokeColorHex,
    double? strokeWidth,
    double? anchorX,
    double? anchorY,
  }) {
    if (element is TextElement) {
      return element.copyWith(
        boundingBox: boundingBox,
        rotation: rotation,
        cornerRadius: cornerRadius,
        opacity: opacity,
        fillColorHex: fillColorHex,
        strokeColorHex: strokeColorHex,
        strokeWidth: strokeWidth,
        anchorX: anchorX,
        anchorY: anchorY,
      );
    }
    if (element is ImageElement) {
      return element.copyWith(
        boundingBox: boundingBox,
        rotation: rotation,
        cornerRadius: cornerRadius,
        opacity: opacity,
        fillColorHex: fillColorHex,
        strokeColorHex: strokeColorHex,
        strokeWidth: strokeWidth,
        anchorX: anchorX,
        anchorY: anchorY,
      );
    }
    if (element is ShapeElement) {
      return element.copyWith(
        boundingBox: boundingBox,
        rotation: rotation,
        cornerRadius: cornerRadius,
        opacity: opacity,
        fillColorHex: fillColorHex,
        strokeColorHex: strokeColorHex,
        strokeWidth: strokeWidth,
        anchorX: anchorX,
        anchorY: anchorY,
      );
    }
    if (element is GroupElement) {
      return element.copyWith(
        boundingBox: boundingBox,
        rotation: rotation,
        cornerRadius: cornerRadius,
        opacity: opacity,
        fillColorHex: fillColorHex,
        strokeColorHex: strokeColorHex,
        strokeWidth: strokeWidth,
        anchorX: anchorX,
        anchorY: anchorY,
      );
    }
    return element;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 264,
      color: Colors.grey[900],
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
              child: _animationsActive && widget.animationsPanel != null
                  ? widget.animationsPanel!
                  : _layersActive && widget.layersPanel != null
                      ? widget.layersPanel!
                      : _buildPanelBody()),
          _buildTabRail(),
        ],
      ),
    );
  }

  Widget _buildTabRail() {
    return Container(
      width: 44,
      color: Colors.grey[850],
      child: Column(
        children: [
          const SizedBox(height: 8),
          _tabButton(InspectorTab.design, Icons.tune_outlined, 'Design'),
          _tabButton(InspectorTab.text, Icons.text_fields, 'Text'),
          _tabButton(InspectorTab.arrange, Icons.layers_outlined, 'Arrange'),
          _tabButton(InspectorTab.slide, Icons.slideshow_outlined, 'Slide'),
          if (widget.animationsPanel != null)
            _viewButton(
              icon: Icons.movie_outlined,
              tooltip: 'Animations',
              active: _animationsActive,
              onTap: () => setState(() {
                final next = !_animationsActive;
                _animationsActive = next;
                if (next) _layersActive = false;
              }),
            ),
          if (widget.layersPanel != null)
            _viewButton(
              icon: Icons.copy_all_outlined,
              tooltip: 'Layers',
              active: _layersActive,
              onTap: () => setState(() {
                final next = !_layersActive;
                _layersActive = next;
                if (next) _animationsActive = false;
              }),
            ),
          const Spacer(),
          if (widget.railFooter != null) widget.railFooter!,
          const SizedBox(height: 4),
          IconButton(
            icon: const Icon(Icons.chevron_right, size: 18, color: Colors.white54),
            tooltip: 'Collapse panel',
            onPressed: () {
              if (_animationsActive) {
                setState(() => _animationsActive = false);
                return;
              }
              if (_layersActive) {
                setState(() => _layersActive = false);
                return;
              }
              widget.onMinimize?.call();
            },
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _viewButton({
    required IconData icon,
    required String tooltip,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: () {
            if (active) {
              widget.onMinimize?.call();
              return;
            }
            onTap();
          },
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: active ? Colors.blueAccent.withValues(alpha: 0.2) : null,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: active ? Colors.blueAccent : Colors.transparent,
                width: 1,
              ),
            ),
            child: Icon(icon,
                size: 18,
                color: active ? Colors.blueAccent : Colors.white54),
          ),
        ),
      ),
    );
  }

  Widget _tabButton(InspectorTab tab, IconData icon, String tooltip) {
    final active = _tab == tab;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: () {
            if (active && !_layersActive && !_animationsActive) {
              widget.onMinimize?.call();
              return;
            }
            setState(() {
              _tab = tab;
              _manualTabLock = true;
              _layersActive = false;
              _animationsActive = false;
            });
          },
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: active ? Colors.blueAccent.withValues(alpha: 0.2) : null,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: active ? Colors.blueAccent : Colors.transparent,
                width: 1,
              ),
            ),
            child: Icon(icon,
                size: 17, color: active ? Colors.blueAccent : Colors.white54),
          ),
        ),
      ),
    );
  }

  Widget _buildPanelBody() {
    switch (_tab) {
      case InspectorTab.design:
        return _buildDesignTab();
      case InspectorTab.text:
        return _buildTextTab();
      case InspectorTab.arrange:
        return _buildArrangeTab();
      case InspectorTab.slide:
        return _buildSlideTab();
    }
  }

  Widget _scrollable(List<Widget> children) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _emptyHint(String text) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white38, fontSize: 12)),
      ),
    );
  }

  Widget _buildDesignTab() {
    final element = widget.selectedElement;
    if (element == null) return _emptyHint('Select an element to edit its design.');
    final box = element.boundingBox;

    return _scrollable([
      PropertyCard(
        icon: Icons.open_with,
        label: 'Position',
        child: Column(
          children: [
            ScrubField(
              value: box[0],
              min: -5000,
              max: 10000,
              onChanged: (v) => widget.onUpdate(_with(element, boundingBox: [v, box[1], box[2], box[3]])),
              suffix: 'X',
            ),
            const SizedBox(height: 8),
            ScrubField(
              value: box[1],
              min: -5000,
              max: 10000,
              onChanged: (v) => widget.onUpdate(_with(element, boundingBox: [box[0], v, box[2], box[3]])),
              suffix: 'Y',
            ),
          ],
        ),
      ),
      PropertyCard(
        icon: Icons.photo_size_select_small,
        label: 'Size',
        child: Column(
          children: [
            ScrubField(
              value: box[2],
              min: 4,
              max: 4000,
              onChanged: (v) => widget.onUpdate(_with(element, boundingBox: [box[0], box[1], v, box[3]])),
              suffix: 'W',
            ),
            const SizedBox(height: 8),
            ScrubField(
              value: box[3],
              min: 4,
              max: 4000,
              onChanged: (v) => widget.onUpdate(_with(element, boundingBox: [box[0], box[1], box[2], v])),
              suffix: 'H',
            ),
          ],
        ),
      ),
      PropertyCard(
        icon: Icons.rotate_right,
        label: 'Rotation',
        trailing: _anchorBadge(element),
        child: ScrubField(
          value: element.rotation,
          min: -360,
          max: 360,
          suffix: '°',
          pixelsPerUnit: 0.5,
          onChanged: (v) => widget.onUpdate(_copyRotation(element, v)),
        ),
      ),
      PropertyCard(
        icon: Icons.control_camera,
        label: 'Anchor point',
        child: _anchorGrid(element),
      ),
      PropertyCard(
        icon: Icons.rounded_corner,
        label: 'Corner radius',
        child: ScrubField(
          value: element.cornerRadius,
          min: 0,
          max: 200,
          onChanged: (v) => widget.onUpdate(_copyCornerRadius(element, v)),
        ),
      ),
      PropertyCard(
        icon: Icons.opacity,
        label: 'Opacity',
        trailing: Text('${(element.opacity * 100).round()}%',
            style: AppTypography.controlValue),
        child: SliderTheme(
          data: SliderThemeData(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            activeTrackColor: Colors.blueAccent,
            inactiveTrackColor: Colors.grey[700],
            thumbColor: Colors.white,
          ),
          child: Slider(
            value: element.opacity.clamp(0.0, 1.0),
            onChanged: (v) => widget.onUpdate(_copyOpacity(element, v)),
          ),
        ),
      ),
      PropertyCard(
        icon: Icons.format_color_fill,
        label: 'Fill',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ColorField(
              colorHex: element.fillColorHex,
              onChanged: (hex) => widget.onUpdate(_copyFillColor(element, hex)),
              onPickFromCanvas: widget.onStartCanvasColorPick == null
                  ? null
                  : () => widget.onStartCanvasColorPick!(false),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                '#2196F3', '#4CAF50', '#E91E63', '#FF9800', '#9C27B0',
                '#00BCD4', '#FFEB3B', '#FFFFFF', '#000000',
              ]
                  .map((hex) => _swatch(hex, element.fillColorHex,
                      () => widget.onUpdate(_copyFillColor(element, hex))))
                  .toList(),
            ),
          ],
        ),
      ),
      PropertyCard(
        icon: Icons.border_color_outlined,
        label: 'Stroke',
        child: Column(
          children: [
            ScrubField(
              value: element.strokeWidth,
              min: 0,
              max: 40,
              onChanged: (v) => widget
                  .onUpdate(_copyStroke(element, v, element.strokeColorHex)),
              suffix: 'w',
            ),
            const SizedBox(height: 8),
            ColorField(
              compact: true,
              colorHex: element.strokeColorHex ?? '#FFFFFF',
              onChanged: (hex) =>
                  widget.onUpdate(_copyStroke(element, element.strokeWidth, hex)),
              onPickFromCanvas: widget.onStartCanvasColorPick == null
                  ? null
                  : () => widget.onStartCanvasColorPick!(true),
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _anchorBadge(Element element) {
    return Tooltip(
      message: 'Anchor ${(element.anchorX * 100).round()}% / ${(element.anchorY * 100).round()}%, drag the crosshair on canvas to move it',
      waitDuration: const Duration(milliseconds: 300),
      child: Icon(Icons.control_camera, size: 14, color: Colors.orangeAccent),
    );
  }

  Widget _swatch(String hex, String currentHex, VoidCallback onTap) {
    final bool selected = currentHex.toUpperCase() == hex.toUpperCase();
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: parseHexColor(hex),
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? Colors.blueAccent : Colors.white24,
            width: selected ? 2 : 1,
          ),
        ),
      ),
    );
  }

  /// 3x3 dot grid: pick where the rotation pivot sits within the element.
  Widget _anchorGrid(Element element) {
    return Center(
      child: SizedBox(
        width: 66,
        height: 66,
        child: GridView.count(
          crossAxisCount: 3,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final ay in [0.0, 0.5, 1.0])
              for (final ax in [0.0, 0.5, 1.0])
                _anchorDot(element, ax, ay),
          ],
        ),
      ),
    );
  }

  Widget _anchorDot(Element element, double ax, double ay) {
    final bool active = (element.anchorX - ax).abs() < 0.01 &&
        (element.anchorY - ay).abs() < 0.01;
    return InkWell(
      onTap: () => widget.onUpdate(_copyAnchors(element, ax, ay)),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey[800],
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: active ? Colors.orangeAccent : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Center(
          child: Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? Colors.orangeAccent : Colors.white38,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextTab() {
    final element = widget.selectedElement;
    if (element is! TextElement) {
      return _emptyHint('Select a text element to edit its typography.');
    }
    return _scrollable([
      PropertyCard(
        icon: Icons.notes,
        label: 'Content',
        child: TextFormField(
          key: ValueKey('text_${element.id}_${element.text}'),
          initialValue: element.text,
          style: const TextStyle(fontSize: 13, color: Colors.white),
          decoration: _inputDecoration('Text content'),
          onFieldSubmitted: (val) => widget.onUpdate(element.copyWith(text: val)),
        ),
      ),
      TextTypographySection(element: element, onUpdate: widget.onUpdate),
    ]);
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12, color: Colors.white24),
      filled: true,
      fillColor: Colors.grey[800],
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.blueAccent),
      ),
    );
  }

  Widget _buildArrangeTab() {
    final element = widget.selectedElement;
    if (element == null) return _emptyHint('Select an element to arrange it.');
    return _scrollable([
      PropertyCard(
        icon: Icons.layers_outlined,
        label: 'Layer order',
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _orderIcon(Icons.flip_to_front, 'Bring to front', widget.onBringToFront),
            _orderIcon(Icons.arrow_upward, 'Bring forward', widget.onBringForward),
            _orderIcon(Icons.arrow_downward, 'Send backward', widget.onSendBackward),
            _orderIcon(Icons.flip_to_back, 'Send to back', widget.onSendToBack),
          ],
        ),
      ),
      PropertyCard(
        icon: Icons.copy_rounded,
        label: 'Actions',
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.5)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.delete_outline, size: 15),
                label: const Text('Delete', style: TextStyle(fontSize: 12)),
                onPressed: widget.onDeleteSelected,
              ),
            ),
          ],
        ),
      ),
      if (element is ShapeElement)
        PropertyCard(
          icon: Icons.category_outlined,
          label: 'Shape type',
          child: _shapeGrid(element),
        ),
    ]);
  }

  Widget _shapeGrid(ShapeElement element) {
    const types = ['rectangle', 'circle', 'triangle', 'star', 'line', 'arrow'];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: types.map((type) {
        final selected = element.shapeType == type;
        return Tooltip(
          message: type,
          waitDuration: const Duration(milliseconds: 300),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => widget.onUpdate(element.copyWith(shapeType: type)),
            child: Container(
              width: 46,
              height: 36,
              decoration: BoxDecoration(
                color: selected ? Colors.blueAccent.withValues(alpha: 0.2) : Colors.grey[800],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selected ? Colors.blueAccent : Colors.white24,
                  width: 1,
                ),
              ),
              child: CustomPaint(
                painter: ShapePainter(
                  shapeType: type,
                  fillColor: selected ? Colors.blueAccent : Colors.white70,
                  strokeColor: selected ? Colors.blueAccent : Colors.white70,
                  strokeWidth: type == 'line' || type == 'arrow' ? 2.5 : 0,
                  cornerRadius: 2,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _orderIcon(IconData icon, String tooltip, VoidCallback? onPressed) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onPressed,
        child: Container(
          width: 34,
          height: 32,
          decoration: BoxDecoration(
            color: Colors.grey[800],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: Colors.white70),
        ),
      ),
    );
  }

  Widget _buildSlideTab() {
    return _scrollable([
      PropertyCard(
        icon: Icons.wallpaper,
        label: 'Canvas color',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ColorField(
              colorHex: '#FFFFFF',
              onChanged: (hex) => widget.onSlideBackgroundChanged?.call(hex),
              onPickFromCanvas: null,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                '#FFFFFF', '#F5F5F5', '#FFD54F', '#A5D6A7', '#90CAF9',
                '#CE93D8', '#EF9A9A', '#37474F', '#111111',
              ].map((hex) => _swatch(hex, '__none__',
                      () => widget.onSlideBackgroundChanged?.call(hex))).toList(),
            ),
          ],
        ),
      ),
      _emptyHint('Slide-wide settings live here. Select elements to edit\ntheir design, text or arrangement.'),
    ]);
  }
}
