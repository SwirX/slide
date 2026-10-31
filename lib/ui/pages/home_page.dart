import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:slide/core/services/deck_bundle_codec.dart';
import 'package:slide/core/services/recent_decks_store.dart';
import 'package:slide/ui/components/app_title_bar.dart';
import 'package:slide/ui/theme/design.dart';

/// Landing screen: start a deck, open one from disk, or jump back into a
/// recent file shown with its saved slide thumbnail.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<_RecentEntry> _recents = [];
  final Map<String, Uint8List> _thumbnails = {};

  @override
  void initState() {
    super.initState();
    _loadRecents();
  }

  Future<void> _loadRecents() async {
    final entries = <_RecentEntry>[];
    for (final e in RecentDecksStore.instance.load()) {
      final path = e['path'] as String;
      entries.add(_RecentEntry(
        path: path,
        title: (e['title'] ?? '') as String,
        openedAt: DateTime.tryParse((e['openedAt'] ?? '') as String),
        missing: !File(path).existsSync(),
      ));
    }
    if (!mounted) return;
    setState(() => _recents = entries);
    _loadThumbnails();
  }

  /// Thumbnails live inside each .sldeck archive; decoding happens off the
  /// UI isolate, one deck at a time so big decks never pile up.
  Future<void> _loadThumbnails() async {
    for (final entry in _recents) {
      if (_thumbnails.containsKey(entry.path) || entry.missing) continue;
      final path = entry.path;
      final Uint8List? bytes;
      try {
        bytes = await Isolate.run(
            () => DeckBundleCodec.readFirstThumbnailSync(path));
      } catch (_) {
        continue;
      }
      if (!mounted || !File(path).existsSync()) continue;
      setState(() {
        if (bytes != null) _thumbnails[path] = bytes;
      });
    }
  }

  void _openDeck(String path) {
    Navigator.of(context).pushReplacementNamed('/editor', arguments: path);
  }

  void _newDeck() {
    Navigator.of(context).pushReplacementNamed('/editor');
  }

  Future<void> _openFromDisk() async {
    // GTK portals reject bare extension filters, so advertise mime types too.
    const XTypeGroup deckGroup = XTypeGroup(
      label: 'Slide decks',
      extensions: ['sldeck'],
      mimeTypes: ['application/zip'],
    );
    final XFile? file;
    try {
      file = await openFile(acceptedTypeGroups: [deckGroup]);
    } catch (_) {
      return;
    }
    if (file == null || !mounted) return;
    _openDeck(file.path);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Ds.bg,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppTitleBar(title: 'Slide'),
          _header(),
          Expanded(
            child: _recents.isEmpty
                ? _emptyState()
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(0, 28, 0, 32),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1064),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding:
                                  const EdgeInsets.only(left: 4, bottom: 12),
                              child: Text('RECENT DECKS', style: Ds.label),
                            ),
                            Wrap(
                              spacing: 14,
                              runSpacing: 14,
                              children: [
                                for (final entry in _recents)
                                  _DeckCard(
                                    entry: entry,
                                    thumbnail: _thumbnails[entry.path],
                                    onOpen: () => _openDeck(entry.path),
                                    onRemove: () {
                                      RecentDecksStore.instance
                                          .remove(entry.path);
                                      _loadRecents();
                                    },
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    return Container(
      height: 60,
      decoration: const BoxDecoration(
        color: Ds.panel,
        border: Border(bottom: BorderSide(color: Ds.hairline)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1064),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Ds.accent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.slideshow_outlined,
                      size: 17, color: Ds.accent),
                ),
                const SizedBox(width: 10),
                Text('Slide',
                    style: TextStyle(
                        fontFamily: Ds.family,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: Ds.textPrimary)),
                const Spacer(),
                GhostIconButton(
                  icon: Icons.settings_outlined,
                  tooltip: 'Settings',
                  onTap: () => Navigator.of(context).pushNamed('/settings'),
                ),
                const SizedBox(width: 6),
                FlatActionButton(
                  label: 'Open…',
                  icon: Icons.folder_open_outlined,
                  expanded: false,
                  onTap: _openFromDisk,
                ),
                const SizedBox(width: 8),
                PrimaryButton(
                  label: 'New presentation',
                  icon: Icons.add_rounded,
                  onTap: _newDeck,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: Ds.accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.slideshow_outlined,
                size: 34, color: Ds.accent),
          ),
          const SizedBox(height: 20),
          Text('Nothing here yet',
              style: TextStyle(
                  fontFamily: Ds.family,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Ds.textPrimary)),
          const SizedBox(height: 6),
          Text('Create a presentation or open an existing .sldeck file.',
              style: TextStyle(
                  fontFamily: Ds.family, fontSize: 12.5, color: Ds.textTertiary)),
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'New presentation',
            icon: Icons.add_rounded,
            onTap: _newDeck,
          ),
        ],
      ),
    );
  }
}

class _RecentEntry {
  final String path;
  final String title;
  final DateTime? openedAt;
  final bool missing;

  const _RecentEntry({
    required this.path,
    required this.title,
    this.openedAt,
    this.missing = false,
  });

  String get fileName => path.split(Platform.pathSeparator).last;
}

String _relativeDate(DateTime? time) {
  if (time == null) return '';
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inHours < 1) return '${diff.inMinutes} min ago';
  if (diff.inDays < 1) return '${diff.inHours} h ago';
  if (diff.inDays == 1) return 'yesterday';
  if (diff.inDays < 7) return '${diff.inDays} days ago';
  return '${time.day}/${time.month}/${time.year}';
}

/// One recent deck card: saved slide thumbnail on top, title and file info
/// underneath, hover reveals an Open pill and a remove-from-list action.
class _DeckCard extends StatefulWidget {
  final _RecentEntry entry;
  final Uint8List? thumbnail;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  const _DeckCard({
    required this.entry,
    required this.thumbnail,
    required this.onOpen,
    required this.onRemove,
  });

  @override
  State<_DeckCard> createState() => _DeckCardState();
}

class _DeckCardState extends State<_DeckCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    return MouseRegion(
      cursor: entry.missing ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: entry.missing ? null : widget.onOpen,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 224,
          decoration: BoxDecoration(
            color: Ds.panel,
            borderRadius: BorderRadius.circular(Ds.rLg),
            border: Border.all(
              color: _hover && !entry.missing ? Ds.accent : Ds.hairline,
            ),
            boxShadow: _hover && !entry.missing
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Ds.rLg - 0.5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _thumbArea(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(11, 9, 11, 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title.isEmpty ? 'Untitled deck' : entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: Ds.family,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: entry.missing
                              ? Ds.textTertiary
                              : Ds.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        entry.missing
                            ? '${entry.fileName} — missing'
                            : '${entry.fileName}'
                                '${_relativeDate(entry.openedAt).isEmpty ? '' : ' · ${_relativeDate(entry.openedAt)}'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: Ds.family,
                          fontSize: 10.5,
                          color: Ds.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _thumbArea() {
    final entry = widget.entry;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (entry.missing)
            ColoredBox(color: Ds.bg)
          else if (widget.thumbnail != null)
            Image.memory(widget.thumbnail!, fit: BoxFit.cover)
          else ...[
            const ColoredBox(color: Ds.raised),
            Center(
              child: Icon(Icons.slideshow_outlined,
                  size: 26, color: Colors.white.withValues(alpha: 0.18)),
            ),
          ],
          if (!entry.missing && _hover) ...[
            const ColoredBox(color: Color(0x66000000)),
            Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                decoration: BoxDecoration(
                  color: Ds.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text('Open',
                    style: TextStyle(
                        fontFamily: Ds.family,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white)),
              ),
            ),
          ],
          if (entry.missing)
            Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: Ds.bg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Ds.hairline),
                ),
                child: Text('FILE MISSING',
                    style: TextStyle(
                        fontFamily: Ds.family,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                        color: Ds.textTertiary)),
              ),
            ),
          // Reserve the slot so cards don't shift when hovering.
          Positioned(
            right: 6,
            top: 6,
            width: 24,
            height: 24,
            child: _hover
                ? GhostIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Remove from list',
                    size: 24,
                    iconSize: 13,
                    onTap: widget.onRemove,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
