import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:slide/app/app.dart';
import 'package:slide/core/services/font_library_service.dart';
import 'package:slide/core/services/font_preferences_service.dart';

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
      FontPreferencesService.instance.recordUse(selected);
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
                    : Builder(builder: (context) {
                        final prefs = FontPreferencesService.instance;
                        final rows = <Widget>[];

                        void addHeader(String label) {
                          rows.add(Padding(
                            padding:
                                const EdgeInsets.fromLTRB(8, 8, 8, 3),
                            child: Text(label,
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.1,
                                    color: Colors.white
                                        .withValues(alpha: 0.35))),
                          ));
                        }

                        void addFontRow(String family) {
                          final selected = family == widget.current;
                          final isDefault = family == prefs.defaultFamily;
                          rows.add(_FontRow(
                            family: family,
                            selected: selected,
                            isDefault: isDefault,
                            onTap: () =>
                                Navigator.of(context).pop(family),
                          ));
                        }

                        final matches = results;
                        if (query.isEmpty &&
                            prefs.favorites.isNotEmpty) {
                          addHeader('FAVORITES');
                          prefs.favorites.forEach(addFontRow);
                        }
                        if (query.isEmpty && prefs.recents.isNotEmpty) {
                          addHeader('RECENT');
                          for (final family in prefs.recents) {
                            if (!prefs.favorites.contains(family)) {
                              addFontRow(family);
                            }
                          }
                        }
                        addHeader(query.isEmpty ? 'ALL FONTS' : 'RESULTS');
                        for (final family in matches) {
                          addFontRow(family);
                        }

                        return ListView.builder(
                          itemCount: rows.length + 1,
                          itemBuilder: (context, index) {
                            if (index == rows.length) {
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
                            return rows[index];
                          },
                        );
                      }),              ),
            ],
          ),
        ),
      ),
    );
  }
}


/// One font family row: renders in its own typeface, stars on demand, and
/// offers set-as-default on right click or long press.
class _FontRow extends StatelessWidget {
  final String family;
  final bool selected;
  final bool isDefault;
  final VoidCallback onTap;

  const _FontRow({
    required this.family,
    required this.selected,
    required this.isDefault,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final prefs = FontPreferencesService.instance;
    return GestureDetector(
      onSecondaryTapUp: (details) => _showActions(context, details.globalPosition),
      onLongPressStart: (details) => _showActions(context, details.globalPosition),
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: onTap,
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? Colors.blueAccent.withValues(alpha: 0.2)
                : null,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        family,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontFamily: family,
                            fontSize: 13,
                            color: Colors.white),
                      ),
                    ),
                    if (isDefault) ...[
                      const SizedBox(width: 6),
                      Icon(Icons.push_pin,
                          size: 11, color: Colors.blueAccent.withValues(alpha: 0.8)),
                    ],
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints:
                    const BoxConstraints(minWidth: 26, minHeight: 26),
                icon: Icon(
                  prefs.isFavorite(family)
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  size: 17,
                  color: prefs.isFavorite(family)
                      ? Colors.amberAccent
                      : Colors.white24,
                ),
                tooltip: 'Favorite',
                onPressed: () {
                  prefs.toggleFavorite(family);
                  (context as Element).markNeedsBuild();
                },
              ),
              if (selected)
                const Icon(Icons.check,
                    size: 14, color: Colors.blueAccent),
            ],
          ),
        ),
      ),
    );
  }

  void _showActions(BuildContext context, Offset position) {
    final prefs = FontPreferencesService.instance;
    final RenderBox overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        overlay.globalToLocal(position) & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: [
        const PopupMenuItem(
          value: 'default',
          height: 34,
          child: Row(children: [
            Icon(Icons.push_pin_outlined, size: 14),
            SizedBox(width: 8),
            Text('Set as default', style: TextStyle(fontSize: 12)),
          ]),
        ),
        PopupMenuItem(
          value: 'favorite',
          height: 34,
          child: Row(children: [
            Icon(
              prefs.isFavorite(family)
                  ? Icons.star_border_rounded
                  : Icons.star_rounded,
              size: 14,
            ),
            const SizedBox(width: 8),
            Text(
                prefs.isFavorite(family)
                    ? 'Remove favorite'
                    : 'Add favorite',
                style: const TextStyle(fontSize: 12)),
          ]),
        ),
      ],
    ).then((choice) {
      switch (choice) {
        case 'default':
          prefs.setDefault(family);
        case 'favorite':
          prefs.toggleFavorite(family);
      }
    });
  }
}
