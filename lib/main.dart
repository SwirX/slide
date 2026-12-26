import 'dart:io' show Platform, stdout;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:slide/app/app.dart';
import 'package:slide/core/branding/app_identity.dart';
import 'package:slide/core/startup_trace.dart';
import 'package:slide/mcp/mcp_server.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main(List<String> arguments) async {
  // The headless MCP server mode lets the Slide app act as an MCP server for
  // AI clients (opencode, Claude Desktop, etc.) without ever opening the GUI.
  // It reads JSON-RPC from stdin and writes responses to stdout.
  //
  // Check FIRST, before any Flutter engine or media_kit initialisation:
  // the MCP protocol requires stdout to be clean JSON-RPC only, and any
  // MediaKit registration banner would corrupt the stream.
  if (arguments.contains('--mcp') || arguments.contains('--mcp-mode')) {
    await McpServer().run();
    return;
  }

  StartupTrace.markProcessStart();
  WidgetsFlutterBinding.ensureInitialized();
  // Desktop builds draw their own chrome (AppTitleBar), so the native
  // title bar goes away; other platforms keep the system defaults.
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    try {
      MediaKit.ensureInitialized();
    } catch (_) {
      // Playback degrades to placeholders if the native libs are absent.
    }
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(
      const WindowOptions(
        titleBarStyle: TitleBarStyle.hidden,
        minimumSize: Size(940, 600),
        title: AppIdentity.name,
      ),
      () async {
        await windowManager.setSize(const Size(1280, 800));
        await WindowIconService.apply();
        await windowManager.show();
      },
    );
  }

  // tool/bench.sh parses this line to measure cold open, and --smoke-open
  // gives it a way to time a launch without leaving a window behind.
  SchedulerBinding.instance.addPostFrameCallback((_) {
    stdout.writeln(StartupTrace.firstFrameLine());
    if (arguments.contains('--smoke-open')) {
      windowManager.destroy();
    }
  });

  runApp(const ProviderScope(child: App()));
}
