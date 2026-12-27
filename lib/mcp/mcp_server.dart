import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:slide/mcp/mcp_catalog.dart';
import 'package:slide/mcp/mcp_state.dart';
import 'package:slide/mcp/mcp_tools.dart';

/// A headless MCP server for the Slide editor.
///
/// Speaks JSON-RPC 2.0 over stdin/stdout, which is the transport MCP clients
/// such as opencode and Claude Desktop launch a server process with. Run the
/// app with `--mcp` to enter this mode; no window opens.
///
/// Design notes:
/// - Requests are answered in the order received, because authoring a deck is a
///   sequential conversation: an agent must see the slide id from `build_slide`
///   before it can add anything to that slide.
/// - Tool failures come back as JSON-RPC errors carrying the message, so an
///   agent can correct itself instead of seeing a silent no-op.
class McpServer {
  final McpState state = McpState();
  final IOSink _out;
  final Stream<List<int>> _in;
  final _encoder = const JsonEncoder();

  McpServer({IOSink? out, Stream<List<int>>? input})
      : _out = out ?? stdout,
        _in = input ?? stdin;

  /// Reads one JSON-RPC frame per line until stdin closes.
  Future<void> run() async {
    await for (final line
        in _in.transform(utf8.decoder).transform(const LineSplitter())) {
      if (line.trim().isEmpty) continue;
      final Object? decoded;
      try {
        decoded = jsonDecode(line);
      } on FormatException catch (error) {
        _write({
          'jsonrpc': '2.0',
          'id': null,
          'error': {'code': -32700, 'message': 'Parse error: ${error.message}'},
        });
        continue;
      }
      if (decoded is! Map) continue;
      await _handle(Map<String, dynamic>.from(decoded));
    }
  }

  Future<void> _handle(Map<String, dynamic> request) async {
    final id = request['id'];
    final method = request['method'] as String?;
    final params = request['params'];

    // Notifications carry no id and expect no reply.
    final isNotification = id == null;

    try {
      final result = await _dispatch(method, params);
      if (!isNotification) {
        _write({'jsonrpc': '2.0', 'id': id, 'result': result});
      }
    } on Object catch (error) {
      if (isNotification) return;
      _write({
        'jsonrpc': '2.0',
        'id': id,
        'error': {
          'code': error is ArgumentError || error is StateError ? -32602 : -32603,
          'message': error.toString(),
        },
      });
    }
  }

  Future<Object?> _dispatch(String? method, Object? params) async {
    final args = params is Map
        ? Map<String, dynamic>.from(params)
        : const <String, dynamic>{};

    switch (method) {
      // `initialize` is required by the spec even though there is no version
      // negotiation to do; the client sends it once per connection.
      case 'initialize':
        return {
          'protocolVersion': '2024-11-05',
          'serverInfo': {'name': 'slide-mcp', 'version': '1.0.0'},
          'capabilities': {
            'tools': {'listChanged': false},
          },
          'instructions':
              'Author presentations step by step: create_presentation, then '
              'build_slide per slide, then get_deck to verify, then '
              'save_presentation and export_pptx. Stage coordinates are pixels '
              'on a ${SlideDefaults.width}x${SlideDefaults.height} stage by default.',
        };
      case 'ping':
        return {};
      case 'tools/list':
        return {'tools': McpToolCatalog.asToolSchemas()};
      case 'tools/call':
        return await _callTool(
          args['name'] as String? ?? '',
          Map<String, dynamic>.from(args['arguments'] as Map? ?? const {}),
        );
      default:
        throw ArgumentError('Unknown method "$method"');
    }
  }

  Future<Object?> _callTool(String tool, Map<String, dynamic> args) async {
    // The four file-touching tools need the event loop, so they bypass the
    // synchronous dispatch table in mcp_tools.dart.
    switch (tool) {
      case 'load_presentation':
        await state.loadFromSldeck(_inputPath(args));
        return _wrap(tool, describeDeck(state.requireDeck()));
      case 'save_presentation':
        await state.saveTo(args['path'] as String?);
        return _wrap(tool, {'saved': state.filePath});
      case 'export_pptx':
        final path = _outputPath(args);
        final result = await state.exportToPptx(path);
        return _wrap(tool, {
          'exported': path,
          'byteCount': result.bytes.length,
          'degradedElements': result.degradedCount,
          'droppedElements': result.droppedCount,
          'warnings': [for (final w in result.warnings) w.toJson()],
        });
      case 'import_pptx':
        await state.importFromPptx(_inputPath(args));
        return _wrap(tool, describeDeck(state.requireDeck()));
      default:
        return _wrap(tool, dispatchTool(state, tool, args));
    }
  }

  /// Validates a path the server reads. The file must already exist.
  String _inputPath(Map<String, dynamic> args) {
    final path = _path(args);
    if (!File(path).existsSync()) {
      throw ArgumentError('No file at $path');
    }
    return path;
  }

  /// Validates a path the server writes.
  ///
  /// The file itself is expected not to exist yet; only the directory has to be
  /// there, and reporting it as "no file at" would be actively misleading.
  String _outputPath(Map<String, dynamic> args) {
    final path = _path(args);
    final directory = File(path).parent.path;
    if (!Directory(directory).existsSync()) {
      throw ArgumentError('No directory at $directory to write $path into');
    }
    return path;
  }

  String _path(Map<String, dynamic> args) {
    final path = args['path'] as String?;
    if (path == null || path.trim().isEmpty) {
      throw ArgumentError('"path" is required and must be a filesystem path');
    }
    return path;
  }

  /// Wraps a result in the content shape MCP clients expect for tool output.
  Object _wrap(String tool, Object? payload) {
    final text = const JsonEncoder.withIndent('  ').convert(payload);
    return {
      'content': [
        {'type': 'text', 'text': text},
      ],
      'structuredContent': payload,
      'isError': false,
    };
  }

  void _write(Map<String, Object?> message) {
    _out.writeln(_encoder.convert(message));
  }
}

/// Default stage dimensions quoted in the initialize handshake, so an agent
/// knows the coordinate space before it places anything.
abstract final class SlideDefaults {
  static const int width = 1600;
  static const int height = 900;
}