import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:slide/mcp/mcp_state.dart';
import 'package:slide/mcp/mcp_tools.dart';

/// A minimal MCP server that speaks JSON-RPC over stdin/stdout.
///
/// MCP clients (opencode, Claude Desktop, VS Code) connect to this process by
/// running `dart run slide:mcp_main` (or the compiled binary) as their MCP
/// server choice. The server exposes a rich tool catalogue over the deck
/// editing model, so AI agents can create, edit, and export presentations
/// without ever opening the GUI.
class McpServer {
  final McpState state = McpState();
  final IOSink _out;
  final Stream<List<int>> _in;
  final _encoder = const JsonEncoder();

  McpServer({IOSink? out, Stream<List<int>>? input})
      : _out = out ?? stdout,
        _in = input ?? stdin;

  /// Runs the loop: read stdin line → dispatch → write response.
  Future<void> run() async {
    await for (final line in _in.transform(utf8.decoder).transform(const LineSplitter())) {
      if (line.trim().isEmpty) continue;
      final msg = jsonDecode(line) as Map<String, dynamic>;
      final method = msg['method'] as String?;
      final id = msg['id'];
      try {
        final result = await _dispatch(method, msg['params']);
        if (id != null) _respond(id, result);
      } on Object catch (e) {
        _respondError(id, msg, e);
      }
    }
  }

  void _respond(Object? id, Object? result) {
    _out.writeln(_encoder.convert({
      'jsonrpc': '2.0',
      'id': id,
      'result': result,
    }));
  }

  void _respondError(Object? id, Map<String, dynamic> request, Object error) {
    _out.writeln(_encoder.convert({
      'jsonrpc': '2.0',
      'id': id,
      'error': {
        'code': -32603,
        'message': error.toString(),
      },
    }));
  }

  Future<Object?> _dispatch(String? method, dynamic params) async {
    final p = params is Map ? Map<String, dynamic>.from(params) : <String, dynamic>{};
    return switch (method) {
      'initialize' => {
        'protocolVersion': '2024-11-05',
        'serverInfo': {'name': 'slide-mcp', 'version': '0.1.0'},
        'capabilities': {'tools': <String, dynamic>{}},
      },
      'ping' => {'pong': true},
      'tools/list' => {
        'tools': _toolDefinitions(),
      },
      'tools/call' => _handleToolCall(
        p['name'] as String? ?? '',
        Map<String, dynamic>.from(p['arguments'] as Map? ?? {}),
      ),
      _ => throw ArgumentError('Unknown method: $method'),
    };
  }

  Future<Object?> _handleToolCall(
    String tool,
    Map<String, dynamic> args,
  ) async {
    // Async tools that need the codec go through state directly.
    if (tool == 'export_pptx') {
      final path = args['path'] as String? ?? '';
      final result = await state.exportToPptx(path);
      return {'exported': path, 'byteCount': result.bytes.length};
    }
    if (tool == 'import_pptx') {
      final path = args['path'] as String? ?? '';
      await state.importFromPptx(path);
      return {'imported': true};
    }
    if (tool == 'save_presentation') {
      await state.saveTo(args['path'] as String?);
      return {'saved': state.filePath};
    }
    if (tool == 'load_presentation') {
      final path = args['path'] as String? ?? '';
      await state.loadFromSldeck(path);
      return {'loaded': true, 'slideCount': state.presentation!.slides.length};
    }
    return dispatchTool(state, tool, args);
  }

  List<Map<String, dynamic>> _toolDefinitions() {
    return [
      {
        'name': 'create_presentation',
        'description': 'Create a new blank presentation',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'title': {'type': 'string', 'description': 'Presentation title'},
          },
          'required': [],
        },
      },
      {
        'name': 'load_presentation',
        'description': 'Load an existing .sldeck file',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'path': {'type': 'string', 'description': 'Absolute path to the .sldeck file'},
          },
          'required': ['path'],
        },
      },
      {
        'name': 'get_state',
        'description': 'Get the current presentation summary',
        'inputSchema': {'type': 'object', 'properties': {}, 'required': []},
      },
      {
        'name': 'save_presentation',
        'description': 'Save the current deck to a .sldeck file',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'path': {'type': 'string', 'description': 'Where to save (omit for last used)'},
          },
        },
      },
      {
        'name': 'add_slide',
        'description': 'Add a slide',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'title': {'type': 'string'},
          },
        },
      },
      {
        'name': 'remove_slide',
        'description': 'Remove a slide by id',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'slideId': {'type': 'string'},
          },
          'required': ['slideId'],
        },
      },
      {
        'name': 'add_text',
        'description': 'Add a text box to a slide',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'slideId': {'type': 'string'},
            'text': {'type': 'string'},
            'x': {'type': 'number'},
            'y': {'type': 'number'},
            'width': {'type': 'number'},
            'height': {'type': 'number'},
          },
          'required': ['slideId', 'text'],
        },
      },
      {
        'name': 'add_shape',
        'description': 'Add a preset shape to a slide',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'slideId': {'type': 'string'},
            'geometry': {'type': 'string', 'description': 'rect, ellipse, roundRect, triangle, star5, rightArrow, line…'},
            'x': {'type': 'number'},
            'y': {'type': 'number'},
            'width': {'type': 'number'},
            'height': {'type': 'number'},
            'fillColorHex': {'type': 'string'},
          },
          'required': ['slideId', 'geometry'],
        },
      },
      {
        'name': 'add_image',
        'description': 'Add an image from a file path',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'slideId': {'type': 'string'},
            'path': {'type': 'string'},
            'x': {'type': 'number'},
            'y': {'type': 'number'},
            'width': {'type': 'number'},
            'height': {'type': 'number'},
          },
          'required': ['slideId', 'path'],
        },
      },
      {
        'name': 'add_table',
        'description': 'Add a table grid to a slide',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'slideId': {'type': 'string'},
            'rows': {'type': 'integer'},
            'columns': {'type': 'integer'},
          },
          'required': ['slideId'],
        },
      },
      {
        'name': 'add_chart',
        'description': 'Add a chart with cached series data',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'slideId': {'type': 'string'},
            'chartType': {'type': 'string', 'enum': ['column', 'bar', 'line', 'pie']},
            'categories': {'type': 'array', 'items': {'type': 'string'}},
            'series': {
              'type': 'array',
              'items': {
                'type': 'object',
                'properties': {
                  'name': {'type': 'string'},
                  'values': {'type': 'array', 'items': {'type': 'number'}},
                },
              },
            },
          },
          'required': ['slideId', 'chartType'],
        },
      },
      {
        'name': 'delete_element',
        'description': 'Delete an element by id',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'slideId': {'type': 'string'},
            'elementId': {'type': 'string'},
          },
          'required': ['slideId', 'elementId'],
        },
      },
      {
        'name': 'set_slide_background',
        'description': 'Set a slide background hex colour',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'slideId': {'type': 'string'},
            'colorHex': {'type': 'string'},
          },
          'required': ['slideId', 'colorHex'],
        },
      },
      {
        'name': 'set_slide_notes',
        'description': 'Set speaker notes for a slide',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'slideId': {'type': 'string'},
            'notes': {'type': 'string'},
          },
          'required': ['slideId', 'notes'],
        },
      },
      {
        'name': 'set_theme',
        'description': 'Set presentation theme colours',
        'inputSchema': {
          'type': 'object',
          'properties': {},
        },
      },
      {
        'name': 'update_element',
        'description': 'Update element geometry, style, or content',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'elementId': {'type': 'string'},
          },
          'required': ['elementId'],
        },
      },
      {
        'name': 'export_pptx',
        'description': 'Export the current deck to a .pptx file',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'path': {'type': 'string'},
          },
          'required': ['path'],
        },
      },
      {
        'name': 'import_pptx',
        'description': 'Import a .pptx file, replacing the current deck',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'path': {'type': 'string'},
          },
          'required': ['path'],
        },
      },
    ];
  }
}
