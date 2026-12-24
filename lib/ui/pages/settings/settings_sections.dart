import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:slide/core/branding/app_identity.dart';
import 'package:slide/core/config/app_shortcuts.dart';
import 'package:slide/core/services/font_library_service.dart';
import 'package:slide/core/services/font_preferences_service.dart';
import 'package:slide/core/services/recent_decks_store.dart';
import 'package:slide/core/settings/settings_controller.dart';
import 'package:slide/core/settings/settings_snapshot.dart';
import 'package:slide/ui/pages/settings/settings_catalog.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/theme/design_v2.dart';

/// One settings section's rows.
///
/// Split from the shell so each section is a small widget that watches only the
/// snapshot fields it renders, rather than one page rebuilding for any change.
class SettingsSectionView extends ConsumerWidget {
  const SettingsSectionView({
    super.key,
    required this.section,
    required this.visibleIds,
  });

  final SettingsSection section;

  /// Null means no filter is active. Otherwise only these entry ids render.
  final Set<String>? visibleIds;

  bool _shows(String id) => visibleIds == null || visibleIds!.contains(id);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (section) {
      SettingsSection.general => _GeneralSection(shows: _shows),
      SettingsSection.appearance => _AppearanceSection(shows: _shows),
      SettingsSection.performance => _PerformanceSection(shows: _shows),
      SettingsSection.editing => _EditingSection(shows: _shows),
      SettingsSection.files => _FilesSection(shows: _shows),
      SettingsSection.shortcuts => const _ShortcutsSection(),
      SettingsSection.about => const _AboutSection(),
    };
  }
}

typedef _ShowsPredicate = bool Function(String id);

/// Drops null entries and returns null when a group would render empty, so the
/// caller can omit the whole card instead of showing a heading with no rows.
List<Widget>? _rows(List<Widget?> candidates) {
  final kept = candidates.whereType<Widget>().toList();
  return kept.isEmpty ? null : kept;
}

class _GeneralSection extends ConsumerWidget {
  const _GeneralSection({required this.shows});

  final _ShowsPredicate shows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final autosaveEnabled =
        ref.watch(settingsProvider.select((s) => s.autosaveEnabled));
    final interval =
        ref.watch(settingsProvider.select((s) => s.autosaveIntervalSeconds));
    final saveMode =
        ref.watch(settingsProvider.select((s) => s.defaultSaveMode));
    final notifier = ref.read(settingsProvider.notifier);

    final rows = _rows([
      if (shows('autosave'))
        SettingsRow(
          label: 'Autosave',
          hint: 'Periodically saves the open deck. Untitled decks are skipped '
              'until they have a file to write to.',
          controlWidth: 44,
          control: Align(
            alignment: Alignment.centerRight,
            child: DsSwitch(
              value: autosaveEnabled,
              onChanged: notifier.setAutosaveEnabled,
            ),
          ),
        ),
      if (shows('autosaveInterval') && autosaveEnabled)
        SettingsRow(
          label: 'Autosave interval',
          hint: 'How often the deck is written while you work.',
          control: SelectField<int>(
            value: interval,
            dense: true,
            options: const [
              (15, 'Every 15 seconds'),
              (30, 'Every 30 seconds'),
              (60, 'Every minute'),
              (120, 'Every 2 minutes'),
              (300, 'Every 5 minutes'),
            ],
            onChanged: notifier.setAutosaveInterval,
          ),
        ),
      if (shows('defaultSaveMode'))
        SettingsRow(
          label: 'Default save format',
          hint: 'Full decks embed media and fonts so they open anywhere. '
              'Light documents carry element data only and are much smaller.',
          control: SegmentedChoice<String>(
            value: saveMode,
            semanticGroupLabel: 'Default save format',
            options: const [('full', 'Full'), ('light', 'Light')],
            onChanged: notifier.setDefaultSaveMode,
          ),
        ),
    ]);

    if (rows == null) return const SizedBox.shrink();

    return SettingsGroup(
      title: 'Saving',
      subtitle: SettingsCatalog.descriptionFor(SettingsSection.general),
      icon: SettingsCatalog.iconFor(SettingsSection.general),
      trailing: _ResetButton(section: SettingsSection.general),
      children: rows,
    );
  }
}

class _AppearanceSection extends ConsumerWidget {
  const _AppearanceSection({required this.shows});

  final _ShowsPredicate shows;

  static const List<(String, String)> _accentSwatches = [
    ('#5B8DEF', 'Cobalt'),
    ('#0D99FF', 'Azure'),
    ('#3FCF8E', 'Jade'),
    ('#E5A83C', 'Amber'),
    ('#F24822', 'Vermilion'),
    ('#A78BFA', 'Iris'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(settingsProvider.select((s) => s.accentColorHex));
    final density = ref.watch(settingsProvider.select((s) => s.uiDensity));
    final stageShadow =
        ref.watch(settingsProvider.select((s) => s.showStageShadow));
    final notifier = ref.read(settingsProvider.notifier);

    final rows = _rows([
      if (shows('accentColor'))
        SettingsRow(
          label: 'Accent colour',
          hint: 'Used for selection, focus rings and the active tool.',
          control: _SwatchRow(
            selectedHex: accent,
            swatches: _accentSwatches,
            onSelected: notifier.setAccentColorHex,
          ),
        ),
      if (shows('uiDensity'))
        SettingsRow(
          label: 'Interface density',
          hint: 'Scales panel padding and row heights. Lower fits more on '
              'screen.',
          control: LabeledSlider(
            value: density,
            min: 0.8,
            max: 1.4,
            semanticLabel: 'Interface density',
            formatter: (value) => '${(value * 100).round()}%',
            onChanged: notifier.setUiDensity,
          ),
        ),
      if (shows('stageShadow'))
        SettingsRow(
          label: 'Stage shadow',
          hint: 'Casts a shadow behind the slide to separate it from the '
              'canvas.',
          controlWidth: 44,
          control: Align(
            alignment: Alignment.centerRight,
            child: DsSwitch(
              value: stageShadow,
              onChanged: notifier.setShowStageShadow,
            ),
          ),
        ),
    ]);

    if (rows == null) return const SizedBox.shrink();

    return SettingsGroup(
      title: 'Appearance',
      subtitle: SettingsCatalog.descriptionFor(SettingsSection.appearance),
      icon: SettingsCatalog.iconFor(SettingsSection.appearance),
      trailing: _ResetButton(section: SettingsSection.appearance),
      children: rows,
    );
  }
}

class _PerformanceSection extends ConsumerWidget {
  const _PerformanceSection({required this.shows});

  final _ShowsPredicate shows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    final tierRows = _rows([
      if (shows('qualityTier'))
        SettingsRow(
          label: 'Quality',
          hint: snapshot.qualityTier.description,
          control: SegmentedChoice<QualityTier>(
            value: snapshot.qualityTier,
            semanticGroupLabel: 'Render quality',
            options: [
              for (final tier in QualityTier.values) (tier, tier.label),
            ],
            onChanged: notifier.setQualityTier,
          ),
        ),
    ]);

    final budgetRows = _rows([
      if (shows('imageCache'))
        SettingsRow(
          label: 'Image memory ceiling',
          hint: 'Upper bound on decoded images held in memory. Raising it '
              'speeds up scrolling back through a deck; lowering it cuts '
              'memory use.',
          control: LabeledSlider(
            value: snapshot.effectiveImageCacheMegabytes.toDouble(),
            min: 32,
            max: 1024,
            semanticLabel: 'Image memory ceiling in megabytes',
            formatter: (value) => '${value.round()} MB',
            onChanged: (value) =>
                notifier.setImageCacheMegabytes(value.round()),
          ),
        ),
      if (shows('thumbnailResolution'))
        SettingsRow(
          label: 'Thumbnail resolution',
          hint: 'Longest edge of each slide preview. A 100-slide strip at '
              'double the resolution costs roughly four times the memory.',
          control: LabeledSlider(
            value: snapshot.effectiveThumbnailMaxEdge.toDouble(),
            min: 96,
            max: 640,
            semanticLabel: 'Thumbnail resolution in pixels',
            formatter: (value) => '${value.round()} px',
            onChanged: (value) => notifier.setThumbnailMaxEdge(value.round()),
          ),
        ),
      if (shows('effects'))
        SettingsRow(
          label: 'Shadows and gradients',
          hint: 'Both require an offscreen render pass, which is the largest '
              'single cost on a slide with many elements.',
          controlWidth: 44,
          control: Align(
            alignment: Alignment.centerRight,
            child: DsSwitch(
              value: snapshot.effectsEnabled,
              onChanged: notifier.setEffectsEnabled,
            ),
          ),
        ),
      if (shows('isolateIo'))
        SettingsRow(
          label: 'Background file processing',
          hint: 'Parses decks and PDFs off the UI thread so the window keeps '
              'responding during a large import.',
          controlWidth: 44,
          control: Align(
            alignment: Alignment.centerRight,
            child: DsSwitch(
              value: snapshot.useIsolateForIo,
              onChanged: notifier.setUseIsolateForIo,
            ),
          ),
        ),
    ]);

    final diagnosticRows = _rows([
      if (shows('fpsHud'))
        SettingsRow(
          label: 'Frame rate overlay',
          hint: 'Shows a live frame time graph over the canvas.',
          controlWidth: 44,
          control: Align(
            alignment: Alignment.centerRight,
            child: DsSwitch(
              value: snapshot.showFpsHud,
              onChanged: notifier.setShowFpsHud,
            ),
          ),
        ),
      if (shows('memoryHud'))
        SettingsRow(
          label: 'Memory overlay',
          hint: 'Shows live heap and image-cache usage over the canvas.',
          controlWidth: 44,
          control: Align(
            alignment: Alignment.centerRight,
            child: DsSwitch(
              value: snapshot.showMemoryHud,
              onChanged: notifier.setShowMemoryHud,
            ),
          ),
        ),
    ]);

    if (tierRows == null && budgetRows == null && diagnosticRows == null) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tierRows != null)
          SettingsGroup(
            title: 'Quality',
            subtitle: SettingsCatalog.descriptionFor(
              SettingsSection.performance,
            ),
            icon: SettingsCatalog.iconFor(SettingsSection.performance),
            trailing: _ResetButton(section: SettingsSection.performance),
            children: tierRows,
          ),
        if (budgetRows != null) ...[
          const SizedBox(height: 12),
          SettingsGroup(
            title: 'Budgets',
            subtitle: snapshot.hasPerformanceOverrides
                ? 'Overriding the ${snapshot.qualityTier.label.toLowerCase()} '
                    'preset. Changing the preset clears these.'
                : 'Following the ${snapshot.qualityTier.label.toLowerCase()} '
                    'preset.',
            icon: Icons.memory_rounded,
            children: budgetRows,
          ),
        ],
        if (diagnosticRows != null) ...[
          const SizedBox(height: 12),
          SettingsGroup(
            title: 'Diagnostics',
            subtitle: 'Overlays for measuring the editor while it runs.',
            icon: Icons.monitor_heart_outlined,
            children: diagnosticRows,
          ),
        ],
      ],
    );
  }
}

class _EditingSection extends ConsumerWidget {
  const _EditingSection({required this.shows});

  final _ShowsPredicate shows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    final importedFamilies = FontLibraryService.instance.importedFonts.keys
        .toList()
      ..sort();

    final rows = _rows([
      if (shows('defaultFont'))
        SettingsRow(
          label: 'Default text font',
          hint: 'Applied to newly created text boxes.',
          control: SelectField<String>(
            value: snapshot.defaultFontFamily,
            dense: true,
            options: [
              ('Inter', 'Inter'),
              for (final family in importedFamilies)
                if (family != 'Inter') (family, family),
            ],
            onChanged: (family) {
              notifier.setDefaultFontFamily(family);
              // The font service is still the source of truth for the picker
              // until T41 folds it into the provider.
              FontPreferencesService.instance.setDefault(family);
            },
          ),
        ),
      if (shows('autoKey'))
        SettingsRow(
          label: 'Auto-keyframe by default',
          hint: 'New sessions start with the timeline magnet on, so edits '
              'under the playhead write keyframes automatically.',
          controlWidth: 44,
          control: Align(
            alignment: Alignment.centerRight,
            child: DsSwitch(
              value: snapshot.autoKeyDefault,
              onChanged: notifier.setAutoKeyDefault,
            ),
          ),
        ),
      if (shows('snapToGrid'))
        SettingsRow(
          label: 'Snap to grid',
          hint: 'Aligns dragged elements to the grid.',
          controlWidth: 44,
          control: Align(
            alignment: Alignment.centerRight,
            child: DsSwitch(
              value: snapshot.snapToGrid,
              onChanged: notifier.setSnapToGrid,
            ),
          ),
        ),
      if (shows('gridSize') && snapshot.snapToGrid)
        SettingsRow(
          label: 'Grid size',
          hint: 'Spacing between snap points, in stage pixels.',
          control: LabeledSlider(
            value: snapshot.gridSize,
            min: 2,
            max: 64,
            semanticLabel: 'Grid size in pixels',
            formatter: (value) => '${value.round()} px',
            onChanged: notifier.setGridSize,
          ),
        ),
      if (shows('marquee'))
        SettingsRow(
          label: 'Marquee selects partial',
          hint: 'On, a marquee picks up any element it touches. Off, it '
              'selects only elements it fully encloses.',
          controlWidth: 44,
          control: Align(
            alignment: Alignment.centerRight,
            child: DsSwitch(
              value: snapshot.marqueeSelectsPartial,
              onChanged: notifier.setMarqueeSelectsPartial,
            ),
          ),
        ),
    ]);

    if (rows == null) return const SizedBox.shrink();

    return SettingsGroup(
      title: 'Editing',
      subtitle: SettingsCatalog.descriptionFor(SettingsSection.editing),
      icon: SettingsCatalog.iconFor(SettingsSection.editing),
      trailing: _ResetButton(section: SettingsSection.editing),
      children: rows,
    );
  }
}

class _FilesSection extends ConsumerWidget {
  const _FilesSection({required this.shows});

  final _ShowsPredicate shows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    final rows = _rows([
      if (shows('recentLimit'))
        SettingsRow(
          label: 'Recent decks kept',
          hint: 'How many entries the home screen remembers.',
          control: LabeledSlider(
            value: snapshot.recentDeckLimit.toDouble(),
            min: 3,
            max: 50,
            semanticLabel: 'Recent decks kept',
            formatter: (value) => value.round().toString(),
            onChanged: (value) => notifier.setRecentDeckLimit(value.round()),
          ),
        ),
      if (shows('defaultDirectory'))
        SettingsRow(
          label: 'Default save location',
          hint: snapshot.defaultSaveDirectory ??
              'Not set. The save dialog opens in your documents folder.',
          control: FlatActionButton(
            label: snapshot.defaultSaveDirectory == null ? 'Choose' : 'Clear',
            icon: snapshot.defaultSaveDirectory == null
                ? Icons.folder_open_rounded
                : Icons.close_rounded,
            onTap: () => notifier.setDefaultSaveDirectory(null),
          ),
        ),
      if (shows('legacyWarning'))
        SettingsRow(
          label: 'Warn before overwriting an older format',
          hint: 'Asks first when saving over a deck written by an earlier '
              'version, since features that version cannot read would be '
              'dropped.',
          controlWidth: 44,
          control: Align(
            alignment: Alignment.centerRight,
            child: DsSwitch(
              value: snapshot.confirmLegacyOverwrite,
              onChanged: notifier.setConfirmLegacyOverwrite,
            ),
          ),
        ),
      if (shows('settingsFile'))
        SettingsRow(
          label: 'Settings file',
          hint: notifier.store.file.path,
          control: const SizedBox.shrink(),
          controlWidth: 0,
        ),
    ]);

    if (rows == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: 'Files',
          subtitle: SettingsCatalog.descriptionFor(SettingsSection.files),
          icon: SettingsCatalog.iconFor(SettingsSection.files),
          trailing: _ResetButton(section: SettingsSection.files),
          children: rows,
        ),
        if (visibleIncludesDangerZone(shows)) ...[
          const SizedBox(height: 12),
          _DangerActions(),
        ],
      ],
    );
  }

  /// The danger zone is not an indexed setting, so it shows whenever the Files
  /// section is unfiltered.
  static bool visibleIncludesDangerZone(_ShowsPredicate shows) =>
      shows('recentLimit') && shows('legacyWarning');
}

class _DangerActions extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(settingsProvider.notifier);

    return DangerZone(
      actions: [
        (
          label: 'Clear recent decks',
          consequence: 'Empties the home screen list. Deck files are untouched.',
          onConfirm: () async {
            final confirmed = await confirmDestructive(
              context,
              title: 'Clear recent decks?',
              body: 'The list on the home screen is emptied. No deck files are '
                  'deleted.',
              confirmLabel: 'Clear',
            );
            if (confirmed) RecentDecksStore.instance.clear();
          },
        ),
        (
          label: 'Reset every setting',
          consequence: 'Restores all sections to their defaults immediately.',
          onConfirm: () async {
            final confirmed = await confirmDestructive(
              context,
              title: 'Reset every setting?',
              body: 'All sections return to their defaults. This cannot be '
                  'undone.',
              confirmLabel: 'Reset',
            );
            if (confirmed) notifier.resetAll();
          },
        ),
      ],
    );
  }
}

class _ShortcutsSection extends StatelessWidget {
  const _ShortcutsSection();

  static const List<(String, String)> _bindings = [
    ('Save', 'save'),
    ('Undo', 'undo'),
    ('Redo', 'redo'),
    ('Copy', 'copy'),
    ('Paste', 'paste'),
    ('Duplicate element', 'duplicate'),
    ('Group selection', 'group'),
    ('Present', 'present'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: 'Keyboard shortcuts',
          subtitle: SettingsCatalog.descriptionFor(SettingsSection.shortcuts),
          icon: SettingsCatalog.iconFor(SettingsSection.shortcuts),
          children: [
            for (final binding in _bindings)
              SettingsRow(
                label: binding.$1,
                controlWidth: 150,
                control: Keycaps(combo: AppShortcuts.hint(binding.$2, '')),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SettingsGroup(
          title: 'Tools',
          subtitle: 'Single-key tool switches, active when the canvas has '
              'focus.',
          icon: Icons.build_outlined,
          children: const [
            _ToolLegendRow(key_: 'V', label: 'Select'),
            _ToolLegendRow(key_: 'T', label: 'Text'),
            _ToolLegendRow(key_: 'P', label: 'Pen'),
            _ToolLegendRow(key_: 'I', label: 'Image'),
            _ToolLegendRow(key_: 'R', label: 'Rectangle'),
            _ToolLegendRow(key_: 'O', label: 'Ellipse'),
            _ToolLegendRow(key_: 'W', label: 'Star'),
            _ToolLegendRow(key_: 'L', label: 'Line'),
            _ToolLegendRow(key_: 'A', label: 'Arrow'),
          ],
        ),
      ],
    );
  }
}

class _ToolLegendRow extends StatelessWidget {
  const _ToolLegendRow({required this.key_, required this.label});

  final String key_;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SettingsRow(
      label: label,
      controlWidth: 60,
      control: Keycaps(combo: key_),
    );
  }
}

class _AboutSection extends ConsumerWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(settingsProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: AppIdentity.name,
          subtitle: AppIdentity.tagline,
          icon: SettingsCatalog.iconFor(SettingsSection.about),
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(Ds.rLg),
                  child: Image.asset(
                    AppIdentity.iconAssetFor(128),
                    width: 44,
                    height: 44,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (context, error, stack) => Container(
                      width: 44,
                      height: 44,
                      color: Ds.raised,
                      child: const Icon(Icons.slideshow_outlined,
                          size: 20, color: Ds.textTertiary),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Version ${AppIdentity.version}',
                          style: Ds2.rowLabel),
                      const SizedBox(height: 3),
                      Text(
                        'Built by ${AppIdentity.author} · '
                        '.${AppIdentity.documentExtension} documents',
                        style: Ds2.rowHint,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SettingsRow(
              label: 'Settings file',
              hint: notifier.store.file.path,
              control: const SizedBox.shrink(),
              controlWidth: 0,
            ),
          ],
        ),
      ],
    );
  }
}

class _ResetButton extends ConsumerWidget {
  const _ResetButton({required this.section});

  final SettingsSection section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GhostIconButton(
      icon: Icons.restart_alt_rounded,
      tooltip: 'Reset ${section.label.toLowerCase()} to defaults',
      size: 24,
      iconSize: 14,
      onTap: () => ref.read(settingsProvider.notifier).resetSection(section),
    );
  }
}

/// Accent colour swatches.
///
/// Each swatch carries a name in its tooltip and semantics, so the choice is
/// not conveyed by colour alone.
class _SwatchRow extends StatelessWidget {
  const _SwatchRow({
    required this.selectedHex,
    required this.swatches,
    required this.onSelected,
  });

  final String selectedHex;
  final List<(String, String)> swatches;
  final ValueChanged<String> onSelected;

  static Color _parse(String hex) {
    final cleaned = hex.replaceFirst('#', '');
    final value = int.tryParse(cleaned, radix: 16) ?? 0x5B8DEF;
    return Color(0xFF000000 | value);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        for (final swatch in swatches) ...[
          StatefulSurface(
            onTap: () => onSelected(swatch.$1),
            selected: swatch.$1 == selectedHex,
            semanticLabel: swatch.$2,
            tooltip: swatch.$2,
            borderRadius: BorderRadius.circular(99),
            padding: const EdgeInsets.all(3),
            selectedColor: Colors.transparent,
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: _parse(swatch.$1),
                shape: BoxShape.circle,
                border: Border.all(
                  color: swatch.$1 == selectedHex
                      ? Ds.textPrimary
                      : Colors.transparent,
                  width: 2,
                ),
              ),
              child: swatch.$1 == selectedHex
                  ? const Icon(Icons.check_rounded, size: 11, color: Colors.white)
                  : null,
            ),
          ),
          const SizedBox(width: 2),
        ],
      ],
    );
  }
}
