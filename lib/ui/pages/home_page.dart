import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:slide/core/services/recent_decks_store.dart';
import 'package:slide/ui/theme/design.dart';

/// Minimal landing screen: start a fresh deck or open an existing one.
class _RecentEntry {
  final String path;
  final String title;

  const _RecentEntry({required this.path, required this.title});

  String get fileName => path.split(Platform.pathSeparator).last;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<_RecentEntry> _recents = [];

  @override
  void initState() {
    super.initState();
    _loadRecents();
  }

  void _loadRecents() {
    setState(() {
      _recents = RecentDecksStore.instance
          .load()
          .map((e) => _RecentEntry(
              path: e['path'] as String, title: (e['title'] ?? '') as String))
          .toList();
    });
  }

  void _openDeck(String path) {
    Navigator.of(context).pushReplacementNamed('/editor', arguments: path);
  }

  void _newDeck() {
    Navigator.of(context).pushReplacementNamed('/editor');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF131316),
      body: Center(
        child: Container(
          width: 420,
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 32),
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C21),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.blueAccent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.slideshow_outlined,
                        size: 24, color: Colors.blueAccent),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('Slide',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4)),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _newDeck,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('New presentation'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 22),
              if (_recents.isNotEmpty) ...[
                Text('RECENT',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.1,
                        color: Colors.white.withValues(alpha: 0.35))),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _recents.length,
                    itemBuilder: (context, index) {
                      final entry = _recents[index];
                      return _RecentRow(
                        entry: entry,
                        onOpen: () => _openDeck(entry.path),
                        onRemove: () {
                          RecentDecksStore.instance.remove(entry.path);
                          _loadRecents();
                        },
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}


/// One recent deck row: opens on tap, reveals a remove-from-list action
/// while hovered. Removing only forgets the entry; the file stays on disk.
class _RecentRow extends StatefulWidget {
  final _RecentEntry entry;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  const _RecentRow({
    required this.entry,
    required this.onOpen,
    required this.onRemove,
  });

  @override
  State<_RecentRow> createState() => _RecentRowState();
}

class _RecentRowState extends State<_RecentRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onOpen,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
          decoration: BoxDecoration(
            color: _hover ? Ds.hover : null,
            borderRadius: BorderRadius.circular(Ds.rSm),
          ),
          child: Row(
            children: [
              Icon(
                Icons.description_outlined,
                size: 16,
                color: _hover ? Ds.textSecondary : Ds.textTertiary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.entry.title.isEmpty
                          ? 'Untitled deck'
                          : widget.entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: Ds.family,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color:
                            _hover ? Ds.textPrimary : Ds.textSecondary,
                      ),
                    ),
                    Text(
                      widget.entry.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontFamily: Ds.family,
                          fontSize: 10,
                          color: Ds.textTertiary),
                    ),
                  ],
                ),
              ),
              // Reserve the slot so rows don't shift when hovering.
              SizedBox(
                width: 26,
                height: 26,
                child: _hover
                    ? GhostIconButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Remove from list',
                        size: 26,
                        iconSize: 14,
                        onTap: widget.onRemove,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
