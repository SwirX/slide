import 'package:flutter/material.dart';
import 'package:slide/ui/pages/editor_page.dart';
import 'package:slide/ui/pages/home_page.dart';

final Map<String, Widget Function(BuildContext)> routes = {
  '/': (context) => const HomePage(),
  '/editor': (context) => const EditorPage(),
};
