import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:slide/app/app.dart';
import 'package:slide/core/services/font_library_service.dart';

/// Font family selector whose entries render in their own typeface, listing
/// bundled, system-discovered, and user-imported families.
class FontFamilyPicker extends StatefulWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const FontFamilyPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  State<FontFamilyPicker> createState() => _FontFamilyPickerState();
}

class _FontFamilyPickerState extends State<FontFamilyPicker> {
  List<String> _systemFamilies = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    FontLibraryService.instance.systemFamilies().then((families) {
      if (!mounted) return;
      setState(() {
        _systemFamilies = families;
        _loading = false;
      });
    });
  }

  Future<void> _importFont() async {
    const XTypeGroup fontGroup = XTypeGroup(
      label: 'Fonts',
      extensions: ['ttf', 'otf'],
    );
    final XFile? file =
        await openFile(acceptedTypeGroups: [fontGroup]).catchError((_) => null);
    if (file == null) return;
    try {
      final family = await FontLibraryService.instance.importFontFile(file.path);
      if (!mounted) return;
      setState(() {});
      widget.onChanged(family);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load that font file.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final imported = FontLibraryService.instance.importedFonts.keys.toList()..sort();
    return PopupMenuButton<String>(
      tooltip: 'Choose font family',
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(maxHeight: 320),
      color: Colors.grey[850],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      onSelected: (family) {
        if (family == '__import__') {
          _importFont();
        } else {
          widget.onChanged(family);
        }
      },
      itemBuilder: (context) => [
        _entry(widget.value),
        const PopupMenuDivider(),
        for (final family in imported)
          PopupMenuItem<String>(
            value: family,
            height: 36,
            child: Text(family, style: TextStyle(fontFamily: family, fontSize: 13)),
          ),
        if (imported.isNotEmpty) const PopupMenuDivider(),
        ..._systemFamilies.map(_entry),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: '__import__',
          height: 36,
          child: Row(
            children: [
              Icon(Icons.upload_file, size: 16, color: Colors.white70),
              SizedBox(width: 8),
              Text('Import font file…', style: AppTypography.controlValue),
            ],
          ),
        ),
      ],
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.grey[800],
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                widget.value,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: widget.value, fontSize: 13, color: Colors.white),
              ),
            ),
            if (_loading)
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 1.5),
              )
            else
              const Icon(Icons.expand_more, size: 16, color: Colors.white70),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _entry(String family) {
    return PopupMenuItem<String>(
      value: family,
      height: 36,
      child: Text(
        family,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontFamily: family, fontSize: 13),
      ),
    );
  }
}
