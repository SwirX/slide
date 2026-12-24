import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:slide/core/branding/app_identity.dart';
import 'package:slide/core/settings/settings_controller.dart';
import 'package:slide/core/settings/settings_snapshot.dart';
import 'package:slide/ui/components/app_title_bar.dart';
import 'package:slide/ui/pages/settings/settings_catalog.dart';
import 'package:slide/ui/pages/settings/settings_sections.dart';
import 'package:slide/ui/theme/design.dart';
import 'package:slide/ui/theme/design_v2.dart';

/// App preferences.
///
/// Two panes: a navigation rail listing the sections, and a scrolling detail
/// pane showing one section at a time. One section at a time rather than one
/// long scroll because the section count keeps growing, and a rail turns
/// "where is that setting" into a single glance.
///
/// Search filters across every section at once, so a user who does not know
/// which section owns a setting still finds it. Matching runs over a
/// pre-lowercased index in [SettingsCatalog], not over the widget tree.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  SettingsSection _section = SettingsSection.general;
  String _query = '';

  /// Rebuilt only when the query changes, not on every frame, because matching
  /// scans the whole catalogue.
  Set<String>? _visibleIds;
  Set<SettingsSection> _matchingSections = SettingsSection.values.toSet();

  final ScrollController _detailScroll = ScrollController();

  /// Captured during the first build.
  ///
  /// `ref` is unusable from `dispose`, so the notifier is held directly to
  /// flush pending writes on close. Without this, a change made in the moment
  /// before the page closes is lost to the debounce.
  SettingsNotifier? _notifier;

  @override
  void dispose() {
    _detailScroll.dispose();
    _notifier?.flush();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    if (query == _query) return;
    final visible = SettingsCatalog.matchingIds(query);
    final sections = SettingsCatalog.matchingSections(query);

    setState(() {
      _query = query;
      _visibleIds = visible;
      _matchingSections = sections;
      // Jump to the first section that has a hit, so results are on screen
      // without a second click.
      if (sections.isNotEmpty && !sections.contains(_section)) {
        _section = sections.first;
      }
    });
    if (_detailScroll.hasClients) _detailScroll.jumpTo(0);
  }

  bool get _hasQuery => _query.trim().isNotEmpty;

  bool get _currentSectionHasResults =>
      !_hasQuery || _matchingSections.contains(_section);

  @override
  Widget build(BuildContext context) {
    _notifier = ref.read(settingsProvider.notifier);
    final sections = SettingsSection.values;

    return Scaffold(
      backgroundColor: Ds.bg,
      body: Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.escape): _CloseIntent(),
        },
        child: Actions(
          actions: {
            _CloseIntent: CallbackAction<_CloseIntent>(
              onInvoke: (_) {
                Navigator.of(context).maybePop();
                return null;
              },
            ),
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTitleBar(title: '${AppIdentity.name} — Settings'),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    NavigationRail2(
                      selectedIndex: sections.indexOf(_section),
                      onSelected: (index) {
                        setState(() => _section = sections[index]);
                        if (_detailScroll.hasClients) _detailScroll.jumpTo(0);
                      },
                      header: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
                        child: FilterField(
                          hint: 'Search settings',
                          onChanged: _onQueryChanged,
                        ),
                      ),
                      items: [
                        for (final section in sections)
                          (
                            icon: SettingsCatalog.iconFor(section),
                            label: section.label,
                            badge: _hasQuery &&
                                    _matchingSections.contains(section)
                                ? '•'
                                : null,
                          ),
                      ],
                      footer: _RailFooter(query: _query),
                    ),
                    Expanded(
                      child: _DetailPane(
                        controller: _detailScroll,
                        section: _section,
                        visibleIds: _visibleIds,
                        query: _query,
                        hasResults: _currentSectionHasResults,
                      ),
                    ),
                  ],
                ),
              ),
              // Confirmation lives at the bottom, where a dialog's actions
              // belong. In the title bar it read as window chrome, and the eye
              // does not look there to finish a task.
              const _SettingsFooter(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Footer action bar.
///
/// Settings apply immediately, so the button dismisses rather than commits; the
/// copy says so instead of implying a save step that does not exist.
class _SettingsFooter extends StatelessWidget {
  const _SettingsFooter();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(Ds2.gutter, 10, Ds2.gutter, 12),
      decoration: const BoxDecoration(
        color: Ds2.sunken,
        border: Border(top: BorderSide(color: Ds.hairline)),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline_rounded,
              size: 13, color: Ds2.positive),
          const SizedBox(width: 7),
          Expanded(
            child: Text('Changes apply immediately', style: Ds2.rowHint),
          ),
          PrimaryButton(
            label: 'Done',
            icon: Icons.check_rounded,
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }
}

class _CloseIntent extends Intent {
  const _CloseIntent();
}

class _DetailPane extends StatelessWidget {
  const _DetailPane({
    required this.controller,
    required this.section,
    required this.visibleIds,
    required this.query,
    required this.hasResults,
  });

  final ScrollController controller;
  final SettingsSection section;
  final Set<String>? visibleIds;
  final String query;
  final bool hasResults;

  @override
  Widget build(BuildContext context) {
    if (!hasResults) {
      return Center(child: NoResults(query: query));
    }

    return Scrollbar(
      controller: controller,
      child: SingleChildScrollView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(
          Ds2.gutter + 8,
          Ds2.gutter + 4,
          Ds2.gutter + 8,
          48,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(section.label, style: Ds2.displayTitle),
                const SizedBox(height: 6),
                Text(
                  SettingsCatalog.descriptionFor(section),
                  style: Ds2.rowHint.copyWith(fontSize: 12),
                ),
                const SizedBox(height: 20),
                // Keyed on the section so switching panes animates in fresh
                // rather than cross-fading two unrelated layouts.
                AnimatedSwitcher(
                  duration: Motion.sectionSwap,
                  switchInCurve: Motion.enter,
                  switchOutCurve: Motion.out,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.012),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: SettingsSectionView(
                    key: ValueKey('$section-${visibleIds?.length ?? -1}'),
                    section: section,
                    visibleIds: visibleIds,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RailFooter extends StatelessWidget {
  const _RailFooter({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final hasQuery = query.trim().isNotEmpty;
    final matchCount = SettingsCatalog.matchingIds(query)?.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Ds.hairline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              hasQuery
                  ? '$matchCount ${matchCount == 1 ? 'match' : 'matches'}'
                  : '${SettingsCatalog.entries.length} settings',
              style: Ds2.rowHint,
            ),
          ),
          Text('v${AppIdentity.version}', style: Ds2.monoValue),
        ],
      ),
    );
  }
}
