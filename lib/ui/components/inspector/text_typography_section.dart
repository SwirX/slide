import 'package:flutter/material.dart';
import 'package:slide/app/app.dart';
import 'package:slide/document/models/text_element.dart';

const List<String> _availableFontFamilies = [
  'Inter',
  'Roboto',
  'Arial',
  'Helvetica',
  'Georgia',
  'Times New Roman',
  'Courier New',
  'Verdana',
  'Trebuchet MS',
  'Impact',
];

class TextTypographySection extends StatelessWidget {
  final TextElement element;
  final ValueChanged<TextElement> onUpdate;

  const TextTypographySection({
    super.key,
    required this.element,
    required this.onUpdate,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Font', style: AppTypography.sectionLabel),
        const SizedBox(height: 6),
        DropdownButton<String>(
          value:
              _availableFontFamilies.contains(element.fontFamily)
                  ? element.fontFamily
                  : 'Inter',
          isExpanded: true,
          dropdownColor: Colors.grey[850],
          style: AppTypography.controlValue,
          underline: Container(height: 1, color: Colors.white24),
          items: _availableFontFamilies.map((family) {
            return DropdownMenuItem(value: family, child: Text(family));
          }).toList(),
          onChanged: (family) {
            if (family != null) onUpdate(element.copyWith(fontFamily: family));
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButton<int>(
                value: element.fontWeightValue,
                isExpanded: true,
                dropdownColor: Colors.grey[850],
                style: AppTypography.controlValue,
                underline: Container(height: 1, color: Colors.white24),
                items: const [
                  DropdownMenuItem(value: 300, child: Text('Light')),
                  DropdownMenuItem(value: 400, child: Text('Regular')),
                  DropdownMenuItem(value: 500, child: Text('Medium')),
                  DropdownMenuItem(value: 600, child: Text('Semibold')),
                  DropdownMenuItem(value: 700, child: Text('Bold')),
                  DropdownMenuItem(value: 800, child: Text('Extra Bold')),
                ],
                onChanged: (weight) {
                  if (weight != null) {
                    onUpdate(element.copyWith(fontWeightValue: weight));
                  }
                },
              ),
            ),
            IconButton(
              tooltip: 'Decrease font size',
              icon: const Icon(Icons.remove, size: 16),
              visualDensity: VisualDensity.compact,
              onPressed: () => onUpdate(
                element.copyWith(fontSize: (element.fontSize - 2).clamp(8, 200)),
              ),
            ),
            Text('${element.fontSize}', style: AppTypography.controlValue),
            IconButton(
              tooltip: 'Increase font size',
              icon: const Icon(Icons.add, size: 16),
              visualDensity: VisualDensity.compact,
              onPressed: () => onUpdate(
                element.copyWith(fontSize: (element.fontSize + 2).clamp(8, 200)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _buildStyleToggleRow(),
        const SizedBox(height: 8),
        _buildAlignmentRows(),
      ],
    );
  }

  Widget _buildStyleToggleRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _styleToggle(
          tooltip: 'Bold',
          icon: Icons.format_bold,
          isActive: element.fontWeightValue >= 700,
          onToggle: (active) => onUpdate(
            element.copyWith(fontWeightValue: active ? 700 : 400),
          ),
        ),
        _styleToggle(
          tooltip: 'Italic',
          icon: Icons.format_italic,
          isActive: element.isItalic,
          onToggle: (active) => onUpdate(element.copyWith(isItalic: active)),
        ),
        _styleToggle(
          tooltip: 'Underline',
          icon: Icons.format_underline,
          isActive: element.isUnderline,
          onToggle: (active) =>
              onUpdate(element.copyWith(isUnderline: active)),
        ),
        _styleToggle(
          tooltip: 'Strikethrough',
          icon: Icons.strikethrough_s,
          isActive: element.isStrikethrough,
          onToggle: (active) =>
              onUpdate(element.copyWith(isStrikethrough: active)),
        ),
      ],
    );
  }

  Widget _styleToggle({
    required String tooltip,
    required IconData icon,
    required bool isActive,
    required ValueChanged<bool> onToggle,
  }) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => onToggle(!isActive),
        child: Container(
          width: 34,
          height: 30,
          decoration: BoxDecoration(
            color: isActive ? Colors.blueAccent.withValues(alpha: 0.25) : null,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isActive ? Colors.blueAccent : Colors.white24,
              width: 1,
            ),
          ),
          child: Icon(icon, size: 17, color: Colors.white),
        ),
      ),
    );
  }

  Widget _buildAlignmentRows() {
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        _alignIcon('Align left', Icons.format_align_left, () =>
            onUpdate(element.copyWith(horizontalAlignment: 'left'))),
        _alignIcon('Align center', Icons.format_align_center, () =>
            onUpdate(element.copyWith(horizontalAlignment: 'center'))),
        _alignIcon('Align right', Icons.format_align_right, () =>
            onUpdate(element.copyWith(horizontalAlignment: 'right'))),
        _alignIcon('Align top', Icons.vertical_align_top, () =>
            onUpdate(element.copyWith(verticalAlignment: 'top'))),
        _alignIcon('Align middle', Icons.vertical_align_center, () =>
            onUpdate(element.copyWith(verticalAlignment: 'center'))),
        _alignIcon('Align bottom', Icons.vertical_align_bottom, () =>
            onUpdate(element.copyWith(verticalAlignment: 'bottom'))),
      ],
    );
  }

  Widget _alignIcon(String tooltip, IconData icon, VoidCallback onPressed) {
    final bool isActive = _isAlignActive(tooltip);
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: IconButton(
        icon: Icon(icon, size: 18),
        color: isActive ? Colors.blueAccent : Colors.white70,
        tooltip: null,
        visualDensity: VisualDensity.compact,
        onPressed: onPressed,
      ),
    );
  }

  bool _isAlignActive(String tooltip) {
    switch (tooltip) {
      case 'Align left':
        return element.horizontalAlignment == 'left';
      case 'Align center':
        return element.horizontalAlignment == 'center';
      case 'Align right':
        return element.horizontalAlignment == 'right';
      case 'Align top':
        return element.verticalAlignment == 'top';
      case 'Align middle':
        return element.verticalAlignment == 'center';
      case 'Align bottom':
        return element.verticalAlignment == 'bottom';
      default:
        return false;
    }
  }
}
