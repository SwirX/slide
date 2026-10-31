import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:slide/app/app.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Desktop builds draw their own chrome (AppTitleBar), so the native
  // title bar goes away; other platforms keep the system defaults.
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(
      const WindowOptions(
        titleBarStyle: TitleBarStyle.hidden,
        minimumSize: Size(940, 600),
      ),
      () async {
        await windowManager.setSize(const Size(1280, 800));
        await windowManager.show();
      },
    );
  }
  runApp(const App());
}
