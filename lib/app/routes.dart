import 'package:flutter/material.dart';
import 'package:slide/ui/pages/editor_page.dart';
import 'package:slide/ui/pages/home_page.dart';
import 'package:slide/ui/pages/settings_page.dart';

/// Arguments for the editor route.
///
/// A typed object rather than a bare string so the route can carry both an
/// existing deck path and a starter template without overloading one argument.
class EditorRouteArgs {
  const EditorRouteArgs({this.path, this.templateId});

  /// Existing deck to open. When set, [templateId] is ignored.
  final String? path;

  /// Template to seed a new deck with.
  final String? templateId;
}

final Map<String, Widget Function(BuildContext)> routes = {
  '/': (context) => const HomePage(),
  '/editor': (context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    // A bare string is still accepted for backward compatibility with any
    // caller that pushes just a path.
    if (args is String) return EditorPage(initialPath: args);
    if (args is EditorRouteArgs) {
      return EditorPage(
        initialPath: args.path,
        initialTemplateId: args.templateId,
      );
    }
    return const EditorPage();
  },
  '/settings': (context) => const SettingsPage(),
};
