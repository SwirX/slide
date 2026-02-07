import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:slide/app/app.dart';
import 'package:slide/core/services/font_library_service.dart';

/// Font family selector whose entries render in their own typeface, listing
/// bundled, system-discovered, and user-imported families. The list is
/// virtualized and type-to-search filtered so large font collections stay
/// responsive.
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
  List<String> _families = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refreshFamilies();
  }

  void _refreshFamilies() {
    FontLibraryService.instance.systemFamilies().then((systemFamilies) {
      if (!mounted) return;
      final imported =
          FontLibraryService.instance.importedFonts.keys.toList()..sort();
      setState(() {
        // Imported first so user additions are always visible up top.
        _families = [...imported, ...systemFamilies];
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
      _refreshFamilies();
      widget.onChanged(family);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          content: const Text('Could not load that font file.'),
        ),
      );
    }
  }

  Future<void> _openSheet() async {
    final selected = await showDialog<String>(
      context: context,
      barrierColor: Colors.black54,
      builder: (dialogContext) => _FontSheet(
        families: _families,
        current: widget.value,
        loading: _loading,
      ),
    );
    if (selected == '__import__') {
      await _importFont();
      if (mounted) await _openSheet();
      return;
    }
    if (selected != null && selected != widget.value) {
      widget.onChanged(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: _openSheet,
      borderRadius: BorderRadius.circular(8),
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
                style: TextStyle(
                    fontFamily: widget.value,
                    fontSize: 13,
                    color: Colors.white),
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
}

/// Rounded search sheet listing families lazily; typing filters as you go.
class _FontSheet extends StatefulWidget {
  final List<String> families;
  final String current;
  final bool loading;

  const _FontSheet({
    required this.families,
    required this.current,
    required this.loading,
  });

  @override
  State<_FontSheet> createState() => _FontSheetState();
}

class _FontSheetState extends State<_FontSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final results = query.isEmpty
        ? widget.families
        : widget.families
            .where((f) => f.toLowerCase().contains(query))
            .toList(growable: false);

    return Dialog(
      backgroundColor: const Color(0xFF232327),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320, maxHeight: 420),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                autofocus: true,
                style: const TextStyle(fontSize: 13, color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Search fonts',
                  hintStyle: TextStyle(fontSize: 13, color: Colors.grey[500]),
                  prefixIcon:
                      Icon(Icons.search, size: 17, color: Colors.grey[400]),
                  isDense: true,
                  filled: true,
                  fillColor: Colors.grey[850],
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: const BorderSide(color: Colors.blueAccent),
                  ),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 8),
              Expanded(
                // ListView.builder only builds visible rows, so even hundreds
                // of installed families open instantly.
                child: widget.loading
                    ? const Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child:
                              CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : ListView.builder(
                        itemCount: results.length + 1,
                        itemExtent: 38,
                        itemBuilder: (context, index) {
                          if (index == results.length) {
                            return ListTile(
                              dense: true,
                              visualDensity: VisualDensity.compact,
                              leading: const Icon(Icons.upload_file,
                                  size: 16, color: Colors.white70),
                              title: Text('Import font file...',
                                  style: AppTypography.controlValue),
                              onTap: () =>
                                  Navigator.of(context).pop('__import__'),
                            );
                          }
                          final family = results[index];
                          final selected = family == widget.current;
                          return InkWell(
                            borderRadius: BorderRadius.circular(7),
                            onTap: () => Navigator.of(context).pop(family),
                            child: Container(
                              alignment: Alignment.centerLeft,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: selected
                                    ? Colors.blueAccent.withValues(alpha: 0.2)
                                    : null,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      family,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontFamily: family,
                                          fontSize: 13,
                                          color: Colors.white),
                                    ),
                                  ),
                                  if (selected)
                                    const Icon(Icons.check,
                                        size: 14, color: Colors.blueAccent),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
