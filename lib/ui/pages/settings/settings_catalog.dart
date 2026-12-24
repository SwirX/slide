import 'package:flutter/material.dart';
import 'package:slide/core/settings/settings_snapshot.dart';

/// One searchable setting, so the filter can match on more than a visible label.
///
/// Keywords exist because users search for the concept, not the wording: typing
/// "memory" should surface the image-cache control even though that word does
/// not appear in its label.
class SettingsEntry {
  const SettingsEntry({
    required this.id,
    required this.section,
    required this.label,
    this.hint,
    this.keywords = const [],
  });

  final String id;
  final SettingsSection section;
  final String label;
  final String? hint;
  final List<String> keywords;

  /// Pre-lowercased haystack, built once per entry at construction of the
  /// index rather than per keystroke.
  String get searchHaystack =>
      '${label.toLowerCase()} ${hint?.toLowerCase() ?? ''} '
      '${keywords.join(' ').toLowerCase()}';
}

/// The searchable index of every setting.
///
/// Held as a static list with a memoised lowercase haystack so filtering a
/// keystroke is a substring scan over roughly thirty short strings, not a tree
/// walk over the widget hierarchy.
abstract final class SettingsCatalog {
  static const List<SettingsEntry> entries = [
    // General
    SettingsEntry(
      id: 'autosave',
      section: SettingsSection.general,
      label: 'Autosave',
      hint: 'Periodically saves the open deck. Untitled decks are skipped '
          'until they have a file to write to.',
      keywords: ['save', 'automatic', 'backup', 'recover'],
    ),
    SettingsEntry(
      id: 'autosaveInterval',
      section: SettingsSection.general,
      label: 'Autosave interval',
      hint: 'How often the deck is written while you work.',
      keywords: ['save', 'frequency', 'timer', 'seconds', 'minutes'],
    ),
    SettingsEntry(
      id: 'defaultSaveMode',
      section: SettingsSection.general,
      label: 'Default save format',
      hint: 'Full decks embed media and fonts so they open anywhere. Light '
          'documents carry element data only and are much smaller.',
      keywords: ['format', 'sldeck', 'media', 'fonts', 'portable', 'size'],
    ),

    // Appearance
    SettingsEntry(
      id: 'accentColor',
      section: SettingsSection.appearance,
      label: 'Accent colour',
      hint: 'Used for selection, focus rings and the active tool.',
      keywords: ['colour', 'color', 'theme', 'highlight', 'brand'],
    ),
    SettingsEntry(
      id: 'uiDensity',
      section: SettingsSection.appearance,
      label: 'Interface density',
      hint: 'Scales panel padding and row heights. Lower fits more on screen.',
      keywords: ['compact', 'spacing', 'size', 'scale', 'comfortable'],
    ),
    SettingsEntry(
      id: 'stageShadow',
      section: SettingsSection.appearance,
      label: 'Stage shadow',
      hint: 'Casts a shadow behind the slide to separate it from the canvas.',
      keywords: ['shadow', 'depth', 'canvas', 'elevation'],
    ),

    // Performance
    SettingsEntry(
      id: 'qualityTier',
      section: SettingsSection.performance,
      label: 'Quality',
      hint: 'One preset that sets thumbnail resolution, memory ceiling and '
          'whether shadows and gradients are painted.',
      keywords: [
        'performance',
        'speed',
        'memory',
        'ram',
        'quality',
        'preset',
        'fast',
        'slow',
        'lag',
      ],
    ),
    SettingsEntry(
      id: 'imageCache',
      section: SettingsSection.performance,
      label: 'Image memory ceiling',
      hint: 'Upper bound on decoded images held in memory. Raising it speeds '
          'up scrolling back through a deck; lowering it cuts memory use.',
      keywords: ['memory', 'ram', 'cache', 'images', 'megabytes', 'budget'],
    ),
    SettingsEntry(
      id: 'thumbnailResolution',
      section: SettingsSection.performance,
      label: 'Thumbnail resolution',
      hint: 'Longest edge of each slide preview. A 100-slide strip at double '
          'the resolution costs roughly four times the memory.',
      keywords: ['thumbnail', 'preview', 'strip', 'sidebar', 'resolution'],
    ),
    SettingsEntry(
      id: 'effects',
      section: SettingsSection.performance,
      label: 'Shadows and gradients',
      hint: 'Both require an offscreen render pass, which is the largest single '
          'cost on a slide with many elements.',
      keywords: ['effects', 'shadow', 'gradient', 'blur', 'saveLayer'],
    ),
    SettingsEntry(
      id: 'isolateIo',
      section: SettingsSection.performance,
      label: 'Background file processing',
      hint: 'Parses decks and PDFs off the UI thread so the window keeps '
          'responding during a large import.',
      keywords: ['isolate', 'thread', 'import', 'freeze', 'responsive'],
    ),
    SettingsEntry(
      id: 'fpsHud',
      section: SettingsSection.performance,
      label: 'Frame rate overlay',
      hint: 'Shows a live frame time graph over the canvas.',
      keywords: ['fps', 'hud', 'overlay', 'diagnostics', 'frames'],
    ),
    SettingsEntry(
      id: 'memoryHud',
      section: SettingsSection.performance,
      label: 'Memory overlay',
      hint: 'Shows live heap and image-cache usage over the canvas.',
      keywords: ['memory', 'hud', 'overlay', 'diagnostics', 'heap'],
    ),

    // Editing
    SettingsEntry(
      id: 'defaultFont',
      section: SettingsSection.editing,
      label: 'Default text font',
      hint: 'Applied to newly created text boxes.',
      keywords: ['font', 'typeface', 'family', 'text'],
    ),
    SettingsEntry(
      id: 'autoKey',
      section: SettingsSection.editing,
      label: 'Auto-keyframe by default',
      hint: 'New sessions start with the timeline magnet on, so edits under '
          'the playhead write keyframes automatically.',
      keywords: ['keyframe', 'animation', 'timeline', 'magnet', 'auto'],
    ),
    SettingsEntry(
      id: 'snapToGrid',
      section: SettingsSection.editing,
      label: 'Snap to grid',
      hint: 'Aligns dragged elements to the grid.',
      keywords: ['snap', 'grid', 'align', 'guides'],
    ),
    SettingsEntry(
      id: 'gridSize',
      section: SettingsSection.editing,
      label: 'Grid size',
      hint: 'Spacing between snap points, in stage pixels.',
      keywords: ['grid', 'spacing', 'pixels', 'snap'],
    ),
    SettingsEntry(
      id: 'marquee',
      section: SettingsSection.editing,
      label: 'Marquee selects partial',
      hint: 'On, a marquee picks up any element it touches. Off, it selects '
          'only elements it fully encloses.',
      keywords: ['marquee', 'selection', 'rubber band', 'lasso', 'drag'],
    ),

    // Files
    SettingsEntry(
      id: 'recentLimit',
      section: SettingsSection.files,
      label: 'Recent decks kept',
      hint: 'How many entries the home screen remembers.',
      keywords: ['recent', 'history', 'home', 'list'],
    ),
    SettingsEntry(
      id: 'defaultDirectory',
      section: SettingsSection.files,
      label: 'Default save location',
      hint: 'Where the save dialog opens for a new deck.',
      keywords: ['folder', 'directory', 'path', 'location', 'save'],
    ),
    SettingsEntry(
      id: 'legacyWarning',
      section: SettingsSection.files,
      label: 'Warn before overwriting an older format',
      hint: 'Asks first when saving over a deck written by an earlier version, '
          'since features that version cannot read would be dropped.',
      keywords: ['legacy', 'overwrite', 'sldeck', 'version', 'compatibility'],
    ),
    SettingsEntry(
      id: 'settingsFile',
      section: SettingsSection.files,
      label: 'Settings file',
      hint: 'Where these preferences are stored on disk.',
      keywords: ['settings', 'json', 'path', 'config'],
    ),
  ];

  /// Section icons for the navigation rail.
  static IconData iconFor(SettingsSection section) => switch (section) {
        SettingsSection.general => Icons.tune_rounded,
        SettingsSection.appearance => Icons.palette_outlined,
        SettingsSection.performance => Icons.speed_rounded,
        SettingsSection.editing => Icons.edit_outlined,
        SettingsSection.files => Icons.folder_outlined,
        SettingsSection.shortcuts => Icons.keyboard_outlined,
        SettingsSection.about => Icons.info_outline_rounded,
      };

  static String descriptionFor(SettingsSection section) => switch (section) {
        SettingsSection.general => 'Saving behaviour and document defaults.',
        SettingsSection.appearance => 'Colour, density and canvas chrome.',
        SettingsSection.performance =>
          'Memory ceilings, render quality and diagnostics.',
        SettingsSection.editing => 'Canvas defaults and selection behaviour.',
        SettingsSection.files => 'Recent decks, locations and compatibility.',
        SettingsSection.shortcuts => 'Every keyboard binding, for reference.',
        SettingsSection.about => 'Version, storage paths and diagnostics.',
      };

  /// Entry ids matching [query], as a set for O(1) lookup while building rows.
  ///
  /// An empty or whitespace query returns null, which callers read as "no
  /// filter" and skip the per-row check entirely.
  static Set<String>? matchingIds(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return null;

    final matches = <String>{};
    for (final entry in entries) {
      if (entry.searchHaystack.contains(needle)) matches.add(entry.id);
    }
    return matches;
  }

  /// Sections containing at least one match, so the rail can dim the rest.
  static Set<SettingsSection> matchingSections(String query) {
    final ids = matchingIds(query);
    if (ids == null) return SettingsSection.values.toSet();

    final sections = <SettingsSection>{};
    for (final entry in entries) {
      if (ids.contains(entry.id)) sections.add(entry.section);
    }
    // Reference sections have no indexed rows but are always reachable.
    if (needleMatchesReference(query)) {
      sections
        ..add(SettingsSection.shortcuts)
        ..add(SettingsSection.about);
    }
    return sections;
  }

  /// Whether a query should surface the two reference sections.
  static bool needleMatchesReference(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    const referenceWords = [
      'shortcut',
      'keyboard',
      'key',
      'binding',
      'about',
      'version',
      'licence',
      'license',
      'diagnostic',
    ];
    return referenceWords.any((word) => word.contains(needle) || needle.contains(word));
  }

  static int countFor(SettingsSection section) =>
      entries.where((entry) => entry.section == section).length;
}
