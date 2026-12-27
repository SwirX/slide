/// A JSON-RPC client for [McpServer], shared by the MCP tests.
///
/// Tests drive the server exactly the way an MCP client would: newline-delimited
/// JSON frames in, JSON-RPC replies out. Exercising the real transport keeps the
/// framing itself under test instead of letting the server's internals be
/// called directly.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:slide/mcp/mcp_server.dart';

/// A tool call that failed, carrying the server's JSON-RPC error message.
class McpToolFailure implements Exception {
  final String message;

  const McpToolFailure(this.message);

  @override
  String toString() => message;
}

/// Drives one [McpServer] over an in-memory transport.
class McpAgentHarness {
  final _in = StreamController<List<int>>();
  final _out = StreamController<List<int>>.broadcast();
  final List<Map<String, dynamic>> _received = [];
  int _nextId = 0;

  McpAgentHarness() {
    _out.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
      if (line.trim().isEmpty) return;
      _received.add(Map<String, dynamic>.from(jsonDecode(line) as Map));
    });
    McpServer(input: _in.stream, out: _CollectingSink(_out)).run();
  }

  /// Calls a tool and returns its `structuredContent`.
  ///
  /// Throws [McpToolFailure] with the server's message so a test can assert on
  /// what the agent would have been told.
  Future<Map<String, dynamic>> call(
    String tool, [
    Map<String, dynamic> args = const {},
  ]) async {
    final response = await raw('tools/call', {
      'name': tool,
      'arguments': args,
    });
    if (response.containsKey('error')) {
      throw McpToolFailure(response['error']['message'] as String);
    }
    final result = Map<String, dynamic>.from(response['result'] as Map);
    return Map<String, dynamic>.from(
      (result['structuredContent'] ?? result) as Map,
    );
  }

  /// Sends any JSON-RPC request and returns the whole reply.
  Future<Map<String, dynamic>> raw(
    String method, [
    Map<String, dynamic> params = const {},
  ]) async {
    final id = ++_nextId;
    _in.add(utf8.encode(
      '${jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'method': method,
        'params': params,
      })}\n',
    ));
    return _awaitId(id);
  }

  Future<Map<String, dynamic>> _awaitId(int id) async {
    for (var attempt = 0; attempt < 200; attempt++) {
      for (final message in _received) {
        if (message['id'] == id) return message;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    throw TimeoutException('No response for id $id; got $_received');
  }
}

/// Minimal [IOSink] that forwards to a controller, standing in for stdout.
class _CollectingSink implements IOSink {
  final StreamController<List<int>> _controller;

  _CollectingSink(this._controller);

  @override
  void add(List<int> data) => _controller.add(data);

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _controller.addError(error, stackTrace);

  @override
  Future<void> addStream(Stream<List<int>> stream) =>
      stream.forEach(_controller.add);

  @override
  Future<void> close() async {}

  @override
  Future<void> get done => Future<void>.value();

  @override
  void write(Object? object) => _controller.add(utf8.encode('$object'));

  @override
  void writeln([Object? object = '']) =>
      _controller.add(utf8.encode('$object\n'));

  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) =>
      _controller.add(utf8.encode(objects.join(separator)));

  @override
  void writeCharCode(int charCode) => _controller.add([charCode]);

  @override
  late Encoding encoding;

  @override
  Future<void> flush() async {}
}