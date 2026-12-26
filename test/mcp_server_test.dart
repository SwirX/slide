import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slide/mcp/mcp_server.dart';

class McpTestDriver {
  final _inController = StreamController<List<int>>();
  final _outController = StreamController<List<int>>.broadcast();
  late final McpServer server;
  final List<Map<String, dynamic>> _buffered = [];

  McpTestDriver() {
    _outController.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
      if (line.trim().isEmpty) return;
      _buffered.add(Map<String, dynamic>.from(jsonDecode(line) as Map));
    });
  }

  void start() {
    server = McpServer(
      input: _inController.stream,
      out: _IOSinkTest(_outController),
    );
    server.run();
  }

  void send(Map<String, dynamic> msg) {
    _inController.add(utf8.encode('${jsonEncode(msg)}\n'));
  }

  Future<Map<String, dynamic>> awaitResponse(int id) async {
    for (var i = 0; i < 50; i++) {
      final found = _buffered.where((m) => m['id'] == id);
      if (found.isNotEmpty) return found.first;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    throw TimeoutException('No response for id=$id within 1 s. Buffer: $_buffered');
  }
}

class _IOSinkTest implements IOSink {
  final StreamController<List<int>> _c;
  _IOSinkTest(this._c);

  @override void add(List<int> data) => _c.add(data);
  @override void addError(Object error, [StackTrace? stackTrace]) =>
      _c.addError(error, stackTrace);
  @override Future<void> addStream(Stream<List<int>> stream) =>
      stream.forEach((chunk) => _c.add(chunk));
  @override Future<void> close() async {}
  @override Future<void> get done => Future.value();
  @override void write(Object? object) => _c.add(utf8.encode(object.toString()));
  @override void writeln([Object? object = '']) => _c.add(utf8.encode('$object\n'));
  @override void writeAll(Iterable<Object?> objects, [String separator = '']) =>
      _c.add(utf8.encode(objects.join(separator)));
  @override void writeCharCode(int charCode) => _c.add([charCode]);
  @override void writeEncoded(List<int> encoding) => _c.add(encoding);
  @override late Encoding encoding;
  @override Future<void> flush() async {}
}

void main() {
  late McpTestDriver driver;

  setUp(() {
    driver = McpTestDriver();
    driver.start();
  });

  test('initialize responds with server info', () async {
    driver.send({
      'jsonrpc': '2.0', 'id': 1, 'method': 'initialize', 'params': {},
    });
    final resp = await driver.awaitResponse(1);
    expect(resp['result']['serverInfo']['name'], 'slide-mcp');
    expect(resp['result']['capabilities'], contains('tools'));
  });

  test('ping responds with pong', () async {
    driver.send({'jsonrpc': '2.0', 'id': 2, 'method': 'ping'});
    final resp = await driver.awaitResponse(2);
    expect(resp['result']['pong'], true);
  });

  test('tools/list returns the catalogue', () async {
    driver.send({'jsonrpc': '2.0', 'id': 3, 'method': 'tools/list'});
    final resp = await driver.awaitResponse(3);
    final tools = (resp['result']['tools'] as List).cast<Map>();
    expect(tools.length, greaterThan(10));
    expect(tools.map((t) => t['name']), contains('create_presentation'));
    expect(tools.map((t) => t['name']), contains('add_chart'));
  });

  test('smoke: create, add slide, add text, get state', () async {
    driver.send({
      'jsonrpc': '2.0', 'id': 10, 'method': 'tools/call',
      'params': {'name': 'create_presentation', 'arguments': {'title': 'Demo'}},
    });
    await driver.awaitResponse(10);

    driver.send({
      'jsonrpc': '2.0', 'id': 11, 'method': 'tools/call',
      'params': {'name': 'add_slide', 'arguments': {'title': 'Intro'}},
    });
    final slideResp = await driver.awaitResponse(11);
    final slideId = slideResp['result']['id'];
    expect(slideResp['result']['title'], 'Intro');

    driver.send({
      'jsonrpc': '2.0', 'id': 12, 'method': 'tools/call',
      'params': {'name': 'add_text', 'arguments': {'slideId': slideId, 'text': 'Hello from MCP'}},
    });
    final addTextResp = await driver.awaitResponse(12);
    expect(addTextResp['result']['text'], 'Hello from MCP');

    driver.send({
      'jsonrpc': '2.0', 'id': 13, 'method': 'tools/call',
      'params': {'name': 'get_state', 'arguments': {}},
    });
    final stateResp = await driver.awaitResponse(13);
    final slides = stateResp['result']['slides'] as List;
    expect(slides.length, 1);
    expect(slides[0]['title'], 'Intro');
    expect(slides[0]['elementCount'], 1);
  });
}
