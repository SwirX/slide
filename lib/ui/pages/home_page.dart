import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:slide/core/services/recent_decks_store.dart';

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
                      return InkWell(
                        onTap: () => _openDeck(entry.path),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 7),
                          child: Row(
                            children: [
                              Icon(Icons.description_outlined,
                                  size: 16,
                                  color: Colors.white.withValues(alpha: 0.45)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.title.isEmpty
                                          ? 'Untitled deck'
                                          : entry.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                    Text(entry.fileName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.white
                                                .withValues(alpha: 0.3))),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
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

