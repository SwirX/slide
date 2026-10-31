import 'package:flutter/material.dart';
import 'package:slide/ui/pages/editor_page.dart';
import 'package:slide/ui/pages/home_page.dart';
import 'package:slide/ui/pages/settings_page.dart';

final Map<String, Widget Function(BuildContext)> routes = {
  '/': (context) => const HomePage(),
  '/editor': (context) {
        final args = ModalRoute.of(context)?.settings.arguments;
        return EditorPage(initialPath: args is String ? args : null);
      },
  '/settings': (context) => const SettingsPage(),
};
