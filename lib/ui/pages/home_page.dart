import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:slide/app/routes.dart';
import 'package:slide/core/branding/app_identity.dart';
import 'package:slide/core/services/deck_bundle_codec.dart';
import 'package:slide/core/services/recent_decks_store.dart';
import 'package:slide/document/templates/deck_template.dart';
import 'package:slide/ui/components/app_title_bar.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/theme/design_v2.dart';

/// Landing screen: start from a template, open a deck from disk, or jump back
/// into a recent file shown with its saved thumbnail.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<_RecentEntry> _recents = [];
  final Map<String, Uint8List> _thumbnails = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadRecents();
  }

  Future<void> _loadRecents() async {
    final entries = <_RecentEntry>[];
    for (final raw in RecentDecksStore.instance.load()) {
      final path = raw['path'] as String;
      entries.add(_RecentEntry(
        path: path,
        title: (raw['title'] ?? '') as String,
        openedAt: DateTime.tryParse((raw['openedAt'] ?? '') as String),
        missing: !File(path).existsSync(),
      ));
    }
    if (!mounted) return;
    setState(() {
      _recents = entries;
      _loading = false;
    });
    _loadThumbnails();
  }

  /// Thumbnails live inside each .sldeck archive; decoding runs off the UI
  /// isolate, one deck at a time so a burst of large decks never piles up.
  Future<void> _loadThumbnails() async {
    for (final entry in _recents) {
      if (_thumbnails.containsKey(entry.path) || entry.missing) continue;
      final path = entry.path;
      final Uint8List? bytes;
      try {
        bytes = await Isolate.run<Uint8List?>(
          () => DeckBundleCodec.readFirstThumbnailSync(path),
        );
      } on Object {
        continue;
      }
      if (!mounted || !File(path).existsSync()) continue;
      final resolved = bytes;
      // A local promotes cleanly inside the setState closure, which the
      // captured `final` field-adjacent variable does not.
      if (resolved != null) {
        setState(() => _thumbnails[path] = resolved);
      }
    }
  }

  void _openDeck(String path) {
    Navigator.of(context).pushReplacementNamed(
      '/editor',
      arguments: EditorRouteArgs(path: path),
    );
  }

  void _newFromTemplate(String templateId) {
    Navigator.of(context).pushReplacementNamed(
      '/editor',
      arguments: EditorRouteArgs(templateId: templateId),
    );
  }

  Future<void> _openFromDisk() async {
    const XTypeGroup deckGroup = XTypeGroup(
      label: 'Slide decks',
      extensions: ['sldeck'],
      mimeTypes: ['application/zip'],
    );
    final XFile? file;
    try {
      file = await openFile(acceptedTypeGroups: [deckGroup]);
    } on Object {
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
          const AppTitleBar(title: AppIdentity.name),
          _Header(onOpen: _openFromDisk),
          Expanded(
            child: _loading
                ? const SizedBox.shrink()
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(0, 28, 0, 40),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1080),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _SectionLabel('Start something'),
                              const SizedBox(height: 14),
                              _TemplateRow(onPick: _newFromTemplate),
                              const SizedBox(height: 36),
                              _RecentsSection(
                                recents: _recents,
                                thumbnails: _thumbnails,
                                onOpen: _openDeck,
                                onRemove: (path) {
                                  RecentDecksStore.instance.remove(path);
                                  _loadRecents();
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      decoration: const BoxDecoration(
        color: Ds.panel,
        border: Border(bottom: BorderSide(color: Ds.hairline)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(Ds.rMd + 1),
                  child: Image.asset(
                    AppIdentity.iconAssetFor(64),
                    width: 30,
                    height: 30,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (context, error, stack) => Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: Ds.accent.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.slideshow_outlined,
                          size: 17, color: Ds.accent),
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Text(
                  AppIdentity.name,
                  style: const TextStyle(
                    fontFamily: Ds.family,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: Ds.textPrimary,
                  ),
                ),
                const Spacer(),
                GhostIconButton(
                  icon: Icons.settings_outlined,
                  tooltip: 'Settings',
                  onTap: () => Navigator.of(context).pushNamed('/settings'),
                ),
                const SizedBox(width: 8),
                FlatActionButton(
                  label: 'Open',
                  icon: Icons.folder_open_outlined,
                  expanded: false,
                  onTap: onOpen,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Text(text.toUpperCase(), style: Ds.label),
    );
  }
}

/// A horizontal row of template cards.
class _TemplateRow extends StatelessWidget {
  const _TemplateRow({required this.onPick});

  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [
        for (final template in DeckTemplate.all)
          _TemplateCard(template: template, onTap: () => onPick(template.id)),
      ],
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({required this.template, required this.onTap});

  final DeckTemplate template;
  final VoidCallback onTap;

  static Color _parse(String hex) {
    final value = int.tryParse(hex.replaceFirst('#', ''), radix: 16) ?? 0x5B8DEF;
    return Color(0xFF000000 | value);
  }

  @override
  Widget build(BuildContext context) {
    final accent = _parse(template.accentHex);

    return StatefulSurface(
      onTap: onTap,
      semanticLabel: '${template.name} template',
      borderRadius: BorderRadius.circular(Ds.rLg + 2),
      baseColor: Ds.panel,
      hoverColor: Ds.raised,
      child: Container(
        width: 168,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Ds.rLg + 2),
          border: Border.all(color: Ds.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // A miniature of the template's layout, so the card previews the
            // result rather than just naming it.
            AspectRatio(
              aspectRatio: 16 / 9,
              child: _TemplateGlyph(template: template, accent: accent),
            ),
            const SizedBox(height: 10),
            Text(
              template.name,
              style: Ds2.rowLabel.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              template.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Ds2.rowHint,
            ),
          ],
        ),
      ),
    );
  }
}

/// A tiny abstract preview of a template's structure.
class _TemplateGlyph extends StatelessWidget {
  const _TemplateGlyph({required this.template, required this.accent});

  final DeckTemplate template;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Ds2.sunken,
        borderRadius: BorderRadius.circular(Ds.rMd),
        border: Border.all(color: Ds.hairline),
      ),
      padding: const EdgeInsets.all(14),
      child: CustomPaint(
        painter: _GlyphPainter(templateId: template.id, accent: accent),
        size: Size.infinite,
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter({required this.templateId, required this.accent});

  final String templateId;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final bar = Paint()..color = accent;
    final line = Paint()..color = Ds.textTertiary.withValues(alpha: 0.6);

    RRect rect(double x, double y, double w, double h) => RRect.fromRectAndRadius(
          Rect.fromLTWH(x * size.width, y * size.height, w * size.width,
              h * size.height),
          const Radius.circular(2),
        );

    switch (templateId) {
      case 'title':
        canvas.drawRRect(rect(0.2, 0.42, 0.6, 0.12), bar);
        canvas.drawRRect(rect(0.3, 0.62, 0.4, 0.07), line);
      case 'title-content':
        canvas.drawRRect(rect(0.1, 0.14, 0.5, 0.12), bar);
        canvas.drawRRect(rect(0.1, 0.38, 0.8, 0.06), line);
        canvas.drawRRect(rect(0.1, 0.52, 0.7, 0.06), line);
        canvas.drawRRect(rect(0.1, 0.66, 0.75, 0.06), line);
      case 'section':
        canvas.drawRRect(rect(0.1, 0.4, 0.16, 0.08), bar);
        canvas.drawRRect(rect(0.1, 0.56, 0.6, 0.11), line);
      case 'blank':
      default:
        canvas.drawRRect(
          rect(0.28, 0.42, 0.44, 0.16),
          Paint()
            ..color = Ds.textTertiary.withValues(alpha: 0.3)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) =>
      oldDelegate.templateId != templateId || oldDelegate.accent != accent;
}

class _RecentsSection extends StatelessWidget {
  const _RecentsSection({
    required this.recents,
    required this.thumbnails,
    required this.onOpen,
    required this.onRemove,
  });

  final List<_RecentEntry> recents;
  final Map<String, Uint8List> thumbnails;
  final ValueChanged<String> onOpen;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel('Recent'),
        const SizedBox(height: 14),
        if (recents.isEmpty)
          _EmptyRecents()
        else
          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              for (final entry in recents)
                _DeckCard(
                  entry: entry,
                  thumbnail: thumbnails[entry.path],
                  onOpen: () => onOpen(entry.path),
                  onRemove: () => onRemove(entry.path),
                ),
            ],
          ),
      ],
    );
  }
}

class _EmptyRecents extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Ds.rLg + 2),
        border: Border.all(color: Ds.hairline),
      ),
      child: Column(
        children: [
          Icon(
            Icons.history_rounded,
            size: 26,
            color: Ds.textTertiary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 10),
          Text('No recent decks', style: Ds2.rowLabel),
          const SizedBox(height: 3),
          Text(
            'Decks you open appear here.',
            style: Ds2.rowHint,
          ),
        ],
      ),
    );
  }
}

class _RecentEntry {
  const _RecentEntry({
    required this.path,
    required this.title,
    required this.openedAt,
    required this.missing,
  });

  final String path;
  final String title;
  final DateTime? openedAt;
  final bool missing;

  String get displayTitle {
    if (title.trim().isNotEmpty) return title;
    final name = path.split(Platform.pathSeparator).last;
    final dot = name.lastIndexOf('.');
    return dot <= 0 ? name : name.substring(0, dot);
  }

  String get relativeOpened {
    final when = openedAt;
    if (when == null) return '';
    final delta = DateTime.now().difference(when);
    if (delta.inMinutes < 1) return 'just now';
    if (delta.inHours < 1) return '${delta.inMinutes}m ago';
    if (delta.inDays < 1) return '${delta.inHours}h ago';
    if (delta.inDays < 7) return '${delta.inDays}d ago';
    // A short absolute date without pulling in intl for one call site.
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[when.month - 1]} ${when.day}, ${when.year}';
  }
}

class _DeckCard extends StatefulWidget {
  const _DeckCard({
    required this.entry,
    required this.thumbnail,
    required this.onOpen,
    required this.onRemove,
  });

  final _RecentEntry entry;
  final Uint8List? thumbnail;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  State<_DeckCard> createState() => _DeckCardState();
}

class _DeckCardState extends State<_DeckCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final missing = widget.entry.missing;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: missing ? null : widget.onOpen,
        child: AnimatedContainer(
          duration: Motion.hover,
          curve: Motion.out,
          width: 208,
          decoration: BoxDecoration(
            color: Ds.panel,
            borderRadius: BorderRadius.circular(Ds.rLg + 2),
            border: Border.all(
              color: _hovered && !missing ? Ds.accent : Ds.hairline,
              width: _hovered && !missing ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(Ds.rLg + 1),
                ),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: Ds2.sunken),
                      if (widget.thumbnail != null && !missing)
                        Image.memory(
                          widget.thumbnail!,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                        )
                      else
                        Center(
                          child: Icon(
                            missing
                                ? Icons.link_off_rounded
                                : Icons.slideshow_outlined,
                            size: 24,
                            color: Ds.textTertiary.withValues(alpha: 0.5),
                          ),
                        ),
                      if (_hovered)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: _RemoveButton(onTap: widget.onRemove),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 9, 11, 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.entry.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Ds2.rowLabel.copyWith(
                        fontWeight: FontWeight.w600,
                        color: missing ? Ds.textTertiary : Ds.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      missing ? 'File moved or deleted' : widget.entry.relativeOpened,
                      style: Ds2.rowHint.copyWith(
                        color: missing ? Ds.danger : Ds.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: const Color(0xCC101014),
          borderRadius: BorderRadius.circular(Ds.rSm + 2),
        ),
        child: const Icon(Icons.close_rounded, size: 14, color: Colors.white),
      ),
    );
  }
}
