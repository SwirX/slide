import 'package:flutter/material.dart';
import 'package:slide/core/config/app_shortcuts.dart';
import 'package:slide/core/services/font_library_service.dart';
import 'package:slide/core/services/font_preferences_service.dart';
import 'package:slide/core/services/settings_service.dart';
import 'package:slide/ui/components/app_title_bar.dart';
import 'package:slide/ui/theme/design.dart';

/// App preferences: saving behavior, editing defaults, a shortcut
/// reference, and version info. Values persist through [SettingsService].
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final SettingsService _settings = SettingsService.instance;

  @override
  void initState() {
    super.initState();
    _settings.load();
    FontPreferencesService.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Ds.bg,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTitleBar(
            title: 'Slide — Settings',
            trailing: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FlatActionButton(
                  label: 'Done',
                  icon: Icons.check_rounded,
                  expanded: false,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Settings',
                          style: TextStyle(
                              fontFamily: Ds.family,
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                              color: Ds.textPrimary)),
                      const SizedBox(height: 18),
                      _savingSection(),
                      const SizedBox(height: 14),
                      _editingSection(),
                      const SizedBox(height: 14),
                      _shortcutsSection(),
                      const SizedBox(height: 14),
                      _aboutSection(),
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

  // ------------------------------------------------------------- sections

  Widget _savingSection() {
    return _card(
      icon: Icons.save_outlined,
      title: 'Saving',
      children: [
        _switchRow(
          label: 'Autosave',
          hint:
              'Periodically saves the open deck. Untitled decks are skipped '
              'until they have a file to write to.',
          value: _settings.autosaveEnabled,
          onChanged: (v) => setState(() {
            _settings.setAutosave(enabled: v);
          }),
        ),
        if (_settings.autosaveEnabled) ...[
          const SizedBox(height: 10),
          _row(
            label: 'Autosave interval',
            child: SelectField<int>(
              dense: true,
              value: _settings.autosaveIntervalSeconds,
              options: const [
                (15, 'Every 15 seconds'),
                (30, 'Every 30 seconds'),
                (60, 'Every minute'),
                (120, 'Every 2 minutes'),
                (300, 'Every 5 minutes'),
              ],
              onChanged: (v) => setState(() {
                _settings.setAutosave(intervalSeconds: v);
              }),
            ),
          ),
        ],
        const SizedBox(height: 10),
        _row(
          label: 'Default save format',
          hint: 'Used by Ctrl+S and exports before you pick one explicitly.',
          child: SelectField<String>(
            dense: true,
            value: _settings.defaultSaveMode,
            options: const [
              ('full', 'Full deck (media + fonts)'),
              ('light', 'Light document (elements only)'),
            ],
            onChanged: (v) => setState(() {
              _settings.setDefaultSaveMode(v);
            }),
          ),
        ),
      ],
    );
  }

  Widget _editingSection() {
    final imported = FontLibraryService.instance.importedFonts.keys.toList()
      ..sort();
    final family = FontPreferencesService.instance.defaultFamily;
    return _card(
      icon: Icons.tune_rounded,
      title: 'Editing',
      children: [
        _row(
          label: 'Default text font',
          hint: 'Applied to newly created text boxes.',
          child: SelectField<String>(
            dense: true,
            value: family,
            options: [
              ('Inter', 'Inter'),
              ...imported.map((f) => (f, f)),
            ],
            onChanged: (v) => setState(() {
              FontPreferencesService.instance.setDefault(v);
            }),
          ),
        ),
        const SizedBox(height: 10),
        _switchRow(
          label: 'Auto-keyframe by default',
          hint:
              'New editor sessions start with the timeline magnet on: edits '
              'made under the playhead write keyframes automatically.',
          value: _settings.autoKeyDefault,
          onChanged: (v) => setState(() {
            _settings.setAutoKeyDefault(v);
          }),
        ),
      ],
    );
  }

  Widget _shortcutsSection() {
    final entries = <(String, String)>[
      ('Save', AppShortcuts.hint('save', '')),
      ('Undo', AppShortcuts.hint('undo', '')),
      ('Redo', AppShortcuts.hint('redo', '')),
      ('Duplicate element', AppShortcuts.hint('duplicate', '')),
      ('Copy', AppShortcuts.hint('copy', '')),
      ('Paste', AppShortcuts.hint('paste', '')),
      ('Group selection', AppShortcuts.hint('group', '')),
      ('Ungroup selection', AppShortcuts.activators('ungroup').isEmpty
          ? ''
          : '(Ctrl+Shift+G)'),
      ('Present', AppShortcuts.hint('present', '')),
    ];
    return _card(
      icon: Icons.keyboard_outlined,
      title: 'Keyboard shortcuts',
      children: [
        for (var i = 0; i < entries.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          _row(label: entries[i].$1, child: _keycap(entries[i].$2)),
        ],
        const SizedBox(height: 10),
        Text(
          'Tools: V select · T text · P pen · I image · R shape · O circle · '
          'W star · L line · A arrow. Delete removes the selection; arrows '
          'nudge, Shift+arrows nudge by ten.',
          style: Ds.tiny.copyWith(color: Ds.textTertiary, height: 1.5),
        ),
      ],
    );
  }

  Widget _aboutSection() {
    return _card(
      icon: Icons.info_outline_rounded,
      title: 'About',
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Ds.accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(Icons.slideshow_outlined,
                  size: 19, color: Ds.accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Slide',
                      style: TextStyle(
                          fontFamily: Ds.family,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Ds.textPrimary)),
                  const SizedBox(height: 2),
                  Text('A hand-rolled presentation editor · v1.0.0',
                      style: TextStyle(
                          fontFamily: Ds.family,
                          fontSize: 11,
                          color: Ds.textTertiary)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- parts

  Widget _card({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 15),
      decoration: BoxDecoration(
        color: Ds.panel,
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: Ds.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: Ds.textTertiary),
              const SizedBox(width: 7),
              Text(title.toUpperCase(), style: Ds.label),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _row({required String label, String? hint, required Widget child}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      fontFamily: Ds.family,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: Ds.textPrimary)),
              if (hint != null) ...[
                const SizedBox(height: 2),
                Text(hint,
                    style: Ds.tiny.copyWith(
                        color: Ds.textTertiary, height: 1.35)),
              ],
            ],
          ),
        ),
        const SizedBox(width: 18),
        child,
      ],
    );
  }

  Widget _switchRow({
    required String label,
    required String hint,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return _row(
      label: label,
      hint: hint,
      child: Switch(value: value, onChanged: onChanged),
    );
  }

  Widget _keycap(String combo) {
    final keys =
        combo.replaceAll(RegExp(r'[()]'), '').split('+').where((k) => k.isNotEmpty).toList();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < keys.length; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: Ds.raised,
              borderRadius: BorderRadius.circular(Ds.rSm),
              border: Border.all(color: Ds.hairline),
            ),
            child: Text(keys[i],
                style: TextStyle(
                    fontFamily: Ds.family,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Ds.textSecondary)),
          ),
        ],
      ],
    );
  }
}
