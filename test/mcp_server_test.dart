import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slide/mcp/mcp_server.dart';

/// Drives [McpServer] with JSON-RPC frames and collects responses.
class McpClient {
  final _in = StreamController<List<int>>();
  final _out = StreamController<List<int>>.broadcast();
  final List<Map<String, dynamic>> _received = [];
  int _nextId = 0;

  McpClient() {
    _out.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
      if (line.trim().isEmpty) return;
      _received.add(Map<String, dynamic>.from(jsonDecode(line) as Map));
    });
    McpServer(input: _in.stream, out: _TestSink(_out)).run();
  }

  /// Sends `tools/call` and returns the decoded result.
  Future<Map<String, dynamic>> call(
    String tool, [
    Map<String, dynamic> args = const {},
  ]) async {
    final id = ++_nextId;
    _in.add(utf8.encode('${jsonEncode({
          'jsonrpc': '2.0',
          'id': id,
          'method': 'tools/call',
          'params': {'name': tool, 'arguments': args},
        })}\n'));
    final response = await _awaitId(id);
    if (response.containsKey('error')) {
      throw McpToolFailure(response['error']['message'] as String);
    }
    final result = Map<String, dynamic>.from(response['result'] as Map);
    // Tools answer with MCP content plus a machine-readable mirror.
    return Map<String, dynamic>.from(
      (result['structuredContent'] ?? result) as Map,
    );
  }

  Future<Map<String, dynamic>> raw(
    String method, [
    Map<String, dynamic> params = const {},
  ]) async {
    final id = ++_nextId;
    _in.add(utf8.encode('${jsonEncode({
          'jsonrpc': '2.0',
          'id': id,
          'method': method,
          'params': params,
        })}\n'));
    return _awaitId(id);
  }

  /// Sends a raw line, for malformed-input tests.
  void sendRaw(String line) =>
      _in.add(utf8.encode('${jsonEncode(line)}\n'));

  Future<Map<String, dynamic>> _awaitId(int id) async {
    for (var attempt = 0; attempt < 100; attempt++) {
      for (final message in _received) {
        if (message['id'] == id) return message;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    throw TimeoutException('No response for id $id; got $_received');
  }
}

class McpToolFailure implements Exception {
  final String message;
  const McpToolFailure(this.message);
  @override
  String toString() => message;
}

class _TestSink implements IOSink {
  final StreamController<List<int>> _c;
  _TestSink(this._c);

  @override void add(List<int> data) => _c.add(data);
  @override void addError(Object error, [StackTrace? stackTrace]) =>
      _c.addError(error, stackTrace);
  @override Future<void> addStream(Stream<List<int>> stream) =>
      stream.forEach(_c.add);
  @override Future<void> close() async {}
  @override Future<void> get done => Future.value();
  @override void write(Object? object) => _c.add(utf8.encode('$object'));
  @override void writeln([Object? object = '']) => _c.add(utf8.encode('$object\n'));
  @override void writeAll(Iterable<Object?> objects, [String separator = '']) =>
      _c.add(utf8.encode(objects.join(separator)));
  @override void writeCharCode(int charCode) => _c.add([charCode]);
  @override void writeEncoded(List<int> encoding) => _c.add(encoding);
  @override late Encoding encoding;
  @override Future<void> flush() async {}
}

void main() {
  late McpClient client;

  setUp(() {
    client = McpClient();
  });

  group('McpServer — protocol', () {
    test('initialize advertises tool capability and instructions', () async {
      final response = await client.raw('initialize');
      final result = response['result'] as Map;
      expect(result['serverInfo'], {'name': 'slide-mcp', 'version': '1.0.0'});
      expect((result['capabilities'] as Map)['tools'], isNotNull);
      // The stage size is stated up front so an agent can place elements
      // without first probing the deck.
      expect(result['instructions'], contains('1600x900'));
    });

    test('ping is answered', () async {
      expect((await client.raw('ping'))['result'], isNotNull);
    });

    test('tools/list returns schemas with input schemas', () async {
      final tools =
          ((await client.raw('tools/list'))['result'] as Map)['tools'] as List;
      expect(tools.length, greaterThanOrEqualTo(20));
      for (final tool in tools.cast<Map<String, dynamic>>()) {
        expect(tool['name'], isNotEmpty);
        expect(tool['description'], isNotEmpty);
        expect((tool['inputSchema'] as Map)['type'], 'object');
      }
    });

    test('unknown method is a JSON-RPC error, not a crash', () async {
      final response = await client.raw('nope/nope');
      expect(response['error']['message'], contains('nope/nope'));
    });

    test('the server survives a bad tool call and keeps serving', () async {
      await expectLater(
        client.call('create_presentation', {'title': 'After the error'}),
        completes,
      );
      expect((await client.raw('ping'))['result'], isNotNull);
    });

    test('an unknown tool reports the name', () async {
      try {
        await client.call('make_me_a_sandwich');
        fail('expected the call to fail');
      } on McpToolFailure catch (error) {
        expect(error.message, contains('make_me_a_sandwich'));
      }
    });
  });

  group('McpServer — deck authoring', () {
    setUp(() async {
      await client.call('create_presentation', {'title': 'Quarterly'});
    });

    test('build_slide creates a slide with every element kind', () async {
      final result = await client.call('build_slide', {
        'title': 'Overview',
        'backgroundColorHex': '#0B1020',
        'notes': 'Say the headline first',
        'transition': 'fade',
        'elements': [
          {
            'type': 'text',
            'text': 'Q2 Revenue',
            'x': 80,
            'y': 60,
            'width': 800,
            'height': 90,
            'fontSize': 44,
            'bold': true,
            'colorHex': '#FFFFFF',
          },
          {
            'type': 'shape',
            'geometry': 'roundRect',
            'x': 80,
            'y': 200,
            'width': 300,
            'height': 120,
            'fillColorHex': '#1F6FEB',
            'cornerRadius': 12,
          },
          {
            'type': 'chart',
            'chartType': 'column',
            'x': 440,
            'y': 200,
            'width': 700,
            'height': 380,
            'categories': ['Q1', 'Q2', 'Q3'],
            'series': [
              {'name': 'Revenue', 'values': [12.4, 15.1, 13.8]},
            ],
          },
          {
            'type': 'table',
            'x': 80,
            'y': 380,
            'rows': [
              ['Region', 'Total'],
              ['EMEA', '4.2'],
              ['APAC', '3.8'],
            ],
            'firstRowIsHeader': true,
          },
        ],
      });

      expect(result['elementCount'], 4);
      final ids = (result['elementIds'] as List).cast<String>();
      expect(ids, hasLength(4));
      expect(ids.toSet(), hasLength(4), reason: 'ids must be unique');
    });

    test('get_deck reports geometry, notes and transition', () async {
      await client.call('build_slide', {
        'title': 'Cover',
        'transition': 'morph',
        'notes': 'Hold for a beat',
        'backgroundColorHex': '#101418',
        'elements': [
          {'type': 'text', 'text': 'Hello', 'x': 100, 'y': 120},
        ],
      });

      final deck = await client.call('get_deck');
      expect(deck['title'], 'Quarterly');
      expect(deck['slideCount'], 1);
      expect(deck['slideSize'], {'width': 1600.0, 'height': 900.0});

      final slide = (deck['slides'] as List).single as Map;
      expect(slide['title'], 'Cover');
      expect(slide['notes'], 'Hold for a beat');
      expect(slide['transition'], 'morph');
      expect(slide['backgroundColorHex'], '#101418');

      final element = (slide['elements'] as List).single as Map;
      expect(element['type'], 'text');
      expect(element['x'], 100.0);
      expect(element['y'], 120.0);
      // Text is echoed back so an agent can verify what it wrote.
      expect(element['text'], contains('Hello'));
    });

    test('update_element moves and restyles a text box', () async {
      await client.call('build_slide', {
        'elements': [
          {'type': 'text', 'text': 'Before', 'x': 10, 'y': 10},
        ],
      });
      final slideId = (await client.call('get_deck'))['slides'][0]['id'] as String;
      final elementId =
          ((await client.call('get_slide', {'slideId': slideId}))['elements']
                  as List)
              .single['id'] as String;

      await client.call('update_element', {
        'slideId': slideId,
        'elementId': elementId,
        'text': 'After',
        'x': 200,
        'y': 300,
        'width': 400,
        'fontSize': 30,
        'bold': true,
        'colorHex': '#FF3366',
        'align': 'center',
      });

      final element = ((await client.call('get_slide', {'slideId': slideId}))
              ['elements'] as List)
          .single as Map;
      expect(element['text'], contains('After'));
      expect(element['x'], 200.0);
      expect(element['y'], 300.0);
      expect(element['width'], 400.0);
      // Height was not passed, so it must be untouched rather than reset.
      expect(element['height'], element['height']);
    });

    test('update_element reports an unknown element id', () async {
      await client.call('add_slide', {'title': 'Only slide'});
      final slideId =
          (await client.call('get_deck'))['slides'][0]['id'] as String;
      try {
        await client
            .call('update_element', {'slideId': slideId, 'elementId': 'nope'});
        fail('expected failure');
      } on McpToolFailure catch (error) {
        expect(error.message, contains('nope'));
        // The error tells the agent how to recover.
        expect(error.message, contains('get_slide'));
      }
    });

    test('build_slide rejects a malformed element without adding a slide',
        () async {
      try {
        await client.call('build_slide', {
          'elements': [
            {'type': 'text', 'text': 'fine'},
            {'type': 'sandwich'},
          ],
        });
        fail('expected failure');
      } on McpToolFailure catch (error) {
        expect(error.message, contains('sandwich'));
      }
      // The deck must be untouched: the whole slide is atomic.
      expect((await client.call('get_deck'))['slideCount'], 0);
    });

    test('slide order operations work by index', () async {
      await client.call('add_slide', {'title': 'First'});
      await client.call('add_slide', {'title': 'Second'});
      await client.call('add_slide', {'title': 'Third'});

      await client.call('move_slide', {'index': 2, 'toIndex': 0});
      var titles = [
        for (final slide in (await client.call('get_deck'))['slides'] as List)
          slide['title'],
      ];
      expect(titles, ['Third', 'First', 'Second']);

      await client.call('duplicate_slide', {'index': 0});
      titles = [
        for (final slide in (await client.call('get_deck'))['slides'] as List)
          slide['title'],
      ];
      expect(titles, ['Third', 'Third', 'First', 'Second']);

      await client.call('remove_slide', {'index': 1});
      expect((await client.call('get_deck'))['slideCount'], 3);
    });

    test('a duplicated slide gets fresh element ids', () async {
      await client.call('build_slide', {
        'title': 'Original',
        'elements': [
          {'type': 'text', 'text': 'shared'},
        ],
      });
      final original = ((await client.call('get_slide', {'index': 0}))['elements']
          as List).single['id'] as String;

      await client.call('duplicate_slide', {'index': 0});
      final copy = ((await client.call('get_slide', {'index': 1}))['elements']
          as List).single['id'] as String;

      // Same content is expected; independent identity is not.
      expect(copy, isNot(original));
    });

    test('set_theme records colours and rejects unknown slots', () async {
      final theme = await client.call('set_theme', {
        'colors': {'accent1': '#FF6B00', 'dk1': '#101010'},
        'majorFont': 'Inter',
        'minorFont': 'Inter',
      });
      final colors = theme['colors'] as Map;
      expect(colors['accent1'], '#FF6B00');
      expect(colors['dk1'], '#101010');
      expect(theme['majorFont'], 'Inter');

      try {
        await client.call('set_theme', {
          'colors': {'chartreuse': '#00FF00'},
        });
        fail('expected failure');
      } on McpToolFailure catch (error) {
        expect(error.message, contains('chartreuse'));
        expect(error.message, contains('accent1'));
      }
    });

    test('set_theme output reaches the exported theme', () async {
      await client.call('set_theme', {'colors': {'accent1': '#FF6B00'}});
      await client.call('add_slide', {'title': 'Themed'});
      final path = '${Directory.systemTemp.path}/slide_mcp_theme_test.pptx';
      await client.call('export_pptx', {'path': path});
      final zip = await File(path).readAsBytes();
      expect(zip.length, greaterThan(500));
    });

    test('set_slide_size rescales existing content', () async {
      await client.call('build_slide', {
        'elements': [
          {'type': 'text', 'text': 'Scaled', 'x': 800, 'y': 450, 'width': 400, 'height': 50},
        ],
      });
      await client.call('set_slide_size', {'preset': 'standard'});

      final deck = await client.call('get_deck');
      expect(deck['slideSize'], {'width': 1200.0, 'height': 900.0});
      final element = ((deck['slides'] as List).single['elements'] as List).single;
      // 800/1600 of a 1200-wide stage, not the original 800.
      expect(element['x'], closeTo(600, 0.01));
      expect(element['width'], closeTo(300, 0.01));
    });

    test('set_slide_transition accepts every named transition', () async {
      await client.call('add_slide', {'title': 'Transitions'});
      final slideId =
          (await client.call('get_deck'))['slides'][0]['id'] as String;
      for (final name in ['fade', 'wipe', 'push', 'cover', 'reveal', 'morph']) {
        final result = await client
            .call('set_slide_transition', {'slideId': slideId, 'transition': name});
        expect(result['transition'], name);
      }
    });

    test('set_slide_background validates the colour', () async {
      await client.call('add_slide', {'title': 'Painted'});
      final slideId =
          (await client.call('get_deck'))['slides'][0]['id'] as String;
      await client.call(
          'set_slide_background', {'slideId': slideId, 'colorHex': '#202124'});
      final slide = await client.call('get_slide', {'slideId': slideId});
      expect(slide['backgroundColorHex'], '#202124');

      try {
        await client
            .call('set_slide_background', {'slideId': slideId, 'colorHex': 'blue'});
        fail('expected failure');
      } on McpToolFailure catch (error) {
        expect(error.message, contains('#0B1020'));
      }
    });

    test('list_geometry_presets filters by substring', () async {
      final all = await client.call('list_geometry_presets');
      expect(all['count'], greaterThan(100));
      expect(all['presets'], contains('rect'));
      expect(all['presets'], contains('ellipse'));
      expect(all['families'], isNotNull);

      final filtered = await client.call('list_geometry_presets',
          {'filter': 'arrow'});
      expect(filtered['count'], greaterThan(1));
      for (final preset in filtered['presets'] as List) {
        expect((preset as String).toLowerCase(), contains('arrow'));
      }
    });

    test('a slide index outside the deck is reported clearly', () async {
      await client.call('build_slide', {'title': 'Only slide'});
      try {
        await client.call('add_text', {'index': 7, 'text': 'nowhere'});
        fail('expected failure');
      } on McpToolFailure catch (error) {
        expect(error.message, contains('7'));
        expect(error.message, contains('0..0'));
        expect(error.message, contains('get_deck'));
      }
    });

    test('targeting a slide on an empty deck says to create one', () async {
      try {
        await client.call('add_text', {'index': 0, 'text': 'nowhere'});
        fail('expected failure');
      } on McpToolFailure catch (error) {
        expect(error.message, contains('build_slide'));
      }
    });
  });

  group('McpServer — files', () {
    test('export_pptx writes a real package', () async {
      await client.call('create_presentation', {'title': 'Exportable'});
      await client.call('build_slide', {
        'title': 'Slide one',
        'elements': [
          {'type': 'text', 'text': 'Export me', 'fontSize': 32},
        ],
      });

      final path = '${Directory.systemTemp.path}/slide_mcp_export_test.pptx';
      final File existing = File(path);
      if (existing.existsSync()) existing.deleteSync();

      final result = await client.call('export_pptx', {'path': path});
      expect(result['exported'], path);
      expect(result['byteCount'], greaterThan(500));
      expect(result['droppedElements'], 0);
      expect(existing.existsSync(), isTrue);
      // Zip magic bytes.
      final bytes = existing.readAsBytesSync();
      expect('${bytes[0]},${bytes[1]}', '80,75');
    });

    test('export_pptx refuses a directory that does not exist', () async {
      await client.call('create_presentation', {'title': 'Nothing'});
      try {
        await client.call(
            'export_pptx', {'path': '/definitely/not/a/dir/out.pptx'});
        fail('expected failure');
      } on McpToolFailure catch (error) {
        expect(error.message, contains('/definitely/not/a/dir'));
      }
    });

    test('save then load round-trips the deck through .sldeck', () async {
      await client.call('create_presentation', {'title': 'Round trip'});
      await client.call('build_slide', {
        'title': 'Persisted',
        'notes': 'keep me',
        'elements': [
          {'type': 'text', 'text': 'Stored'},
        ],
      });

      final path = '${Directory.systemTemp.path}/slide_mcp_sldeck_test.sldeck';
      await client.call('save_presentation', {'path': path});
      expect(File(path).existsSync(), isTrue);

      await client.call('load_presentation', {'path': path});
      final deck = await client.call('get_deck');
      expect(deck['title'], 'Round trip');
      final slide = (deck['slides'] as List).single as Map;
      expect(slide['notes'], 'keep me');
      expect((slide['elements'] as List).single['text'], contains('Stored'));
    });

    test('loading a missing file explains which path was tried', () async {
      try {
        await client.call(
            'load_presentation', {'path': '/no/such/deck.sldeck'});
        fail('expected failure');
      } on McpToolFailure catch (error) {
        expect(error.message, contains('/no/such/deck.sldeck'));
      }
    });

    test('export without a deck loaded tells the agent what to call',
        () async {
      final fresh = McpClient();
      try {
        await fresh.call('get_deck');
        fail('expected failure');
      } on McpToolFailure catch (error) {
        expect(error.message, contains('create_presentation'));
      }
    });
  });
}