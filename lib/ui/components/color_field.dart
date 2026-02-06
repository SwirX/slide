import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:slide/core/utils/hex_color.dart';

/// Figma-style compact color row: swatch that opens a picker popover, an
/// editable hex code, and an optional eyedropper shortcut button.
class ColorField extends StatelessWidget {
  final String colorHex;
  final ValueChanged<String> onChanged;
  final VoidCallback? onPickFromCanvas;
  final bool compact;

  const ColorField({
    super.key,
    required this.colorHex,
    required this.onChanged,
    this.onPickFromCanvas,
    this.compact = false,
  });

  Future<void> _openPickerDialog(BuildContext context) async {
    final String originalHex = colorHex;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final Color current = parseHexColor(colorHex);
            return AlertDialog(
              backgroundColor: Colors.grey[900],
              contentPadding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
              content: SizedBox(
                width: 300,
                height: 430,
                child: SingleChildScrollView(
                child: ColorPicker(
                  color: current,
                  onColorChanged: (Color newColor) {
                    onChanged(colorToHex(newColor));
                    setDialogState(() {});
                  },
                  wheelDiameter: 210,
                  pickersEnabled: const <ColorPickerType, bool>{
                    ColorPickerType.primary: false,
                    ColorPickerType.accent: false,
                    ColorPickerType.wheel: true,
                  },
                  showColorCode: true,
                  colorCodeHasColor: true,
                  colorCodePrefixStyle:
                      const TextStyle(color: Colors.white70, fontSize: 12),
                  copyPasteBehavior: const ColorPickerCopyPasteBehavior(
                    copyFormat: ColorPickerCopyFormat.hexRRGGBB,
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          colorHex.toUpperCase(),
                          style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                        ),
                      ),
                      if (onPickFromCanvas != null)
                        IconButton(
                          tooltip: 'Pick from slide',
                          icon: Icon(Icons.colorize, size: 18, color: Colors.grey[300]),
                          onPressed: () {
                            Navigator.of(dialogContext).pop();
                            onPickFromCanvas!();
                          },
                        ),
                    ],
                  ),
                ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    onChanged(originalHex);
                    Navigator.of(dialogContext).pop();
                  },
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final double swatchSize = compact ? 22.0 : 30.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () => _openPickerDialog(context),
          borderRadius: BorderRadius.circular(6),
          child: Container(
            width: swatchSize,
            height: swatchSize,
            decoration: BoxDecoration(
              color: parseHexColor(colorHex),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.white24, width: 1.5),
            ),
          ),
        ),
        if (!compact) ...[
          const SizedBox(width: 8),
          Expanded(
            child: TextFormField(
              key: ValueKey('hex_${colorHex}_${identityHashCode(onChanged)}'),
              initialValue: colorHex.replaceAll('#', '').toUpperCase(),
              style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
              decoration: const InputDecoration(
                isDense: true,
                prefixText: '# ',
                contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                border: OutlineInputBorder(),
              ),
              onFieldSubmitted: (value) {
                final String trimmed = value.trim().replaceAll('#', '');
                final int? parsed = int.tryParse(trimmed, radix: 16);
                if (trimmed.length == 6 && parsed != null) {
                  onChanged('#${trimmed.toUpperCase()}');
                }
              },
            ),
          ),
        ],
        if (onPickFromCanvas != null) ...[
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Pick color from slide',
            icon: const Icon(Icons.colorize, size: 16),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            onPressed: onPickFromCanvas,
          ),
        ],
      ],
    );
  }
}
