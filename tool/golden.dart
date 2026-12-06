#!/usr/bin/env dart
// Golden snapshot CLI: dumps or verifies the normalized model JSON for a deck.
//
// Usage:
//   dart run tool/golden.dart <input.sldeck> [--output PATH]
//   dart run tool/golden.dart <input.sldeck> --verify <golden.json>
//   dart run tool/golden.dart --help
//
// Reads the .sldeck zip directly rather than through DeckBundleCodec: the codec
// imports Flutter for font loading, which makes it unusable from a plain Dart
// CLI. The manifest JSON is the same either way.
//
// PPTX input becomes available in Wave 2 once PptxImporter is implemented; the
// argument is accepted now and rejected with a named error so the harness
// contract does not change when the importer lands.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:slide/testing/golden_snapshot.dart';

const String _manifestEntryName = 'sldeck.json';

const String _usage = '''
golden.dart - normalized model snapshots for golden comparison

Usage:
  dart run tool/golden.dart <input> [options]

Arguments:
  <input>                  path to a .sldeck bundle

Options:
  --output <path>          write the snapshot to a file instead of stdout
  --verify <path>          compare against an existing golden and exit non-zero
                           on any difference
  --help                   print this message

Exit codes:
  0  success, or --verify matched
  1  usage error
  2  input could not be read or parsed
  3  --verify found a difference
''';

void main(List<String> arguments) {
  exit(_run(arguments));
}

/// Separated from `main` because Dart ignores a value returned from `main`;
/// the exit code has to go through `exit`.
int _run(List<String> arguments) {
  if (arguments.isEmpty || arguments.contains('--help')) {
    stdout.write(_usage);
    return arguments.isEmpty ? 1 : 0;
  }

  final options = _parseArguments(arguments);
  if (options == null) return 1;

  final inputFile = File(options.inputPath);
  if (!inputFile.existsSync()) {
    stderr.writeln('input not found: ${options.inputPath}');
    return 2;
  }

  if (options.inputPath.toLowerCase().endsWith('.pptx')) {
    stderr.writeln(
      'pptx input requires PptxImporter, implemented in Wave 2 (T18-T28)',
    );
    return 2;
  }

  final Map<String, dynamic> snapshot;
  try {
    snapshot = GoldenSnapshot.ofManifest(_readManifest(inputFile));
  } on ArchiveException catch (error) {
    stderr.writeln('could not open bundle: ${error.message}');
    return 2;
  } on FormatException catch (error) {
    stderr.writeln('could not parse deck: ${error.message}');
    return 2;
  } on FileSystemException catch (error) {
    stderr.writeln('could not read deck: ${error.message}');
    return 2;
  }

  final encoded = GoldenSnapshot.encode(snapshot);

  if (options.verifyPath != null) {
    return _verify(encoded, options.verifyPath!);
  }

  if (options.outputPath != null) {
    final destination = File(options.outputPath!);
    destination.parent.createSync(recursive: true);
    destination.writeAsStringSync('$encoded\n');
    stdout.writeln('wrote ${options.outputPath}');
    return 0;
  }

  stdout.writeln(encoded);
  return 0;
}

Map<String, dynamic> _readManifest(File bundle) {
  final archive = ZipDecoder().decodeBytes(bundle.readAsBytesSync());
  final entry = archive.findFile(_manifestEntryName);
  if (entry == null) {
    throw const FormatException('bundle has no $_manifestEntryName entry');
  }
  final decoded = jsonDecode(utf8.decode(entry.content as List<int>));
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('$_manifestEntryName is not a JSON object');
  }
  return decoded;
}

int _verify(String actual, String goldenPath) {
  final goldenFile = File(goldenPath);
  if (!goldenFile.existsSync()) {
    stderr.writeln('golden not found: $goldenPath');
    return 2;
  }
  final expected = goldenFile.readAsStringSync().trimRight();
  if (expected == actual.trimRight()) {
    stdout.writeln('golden matches: $goldenPath');
    return 0;
  }
  stderr.writeln('golden differs: $goldenPath');
  stderr.writeln(_firstDifference(expected, actual));
  return 3;
}

String _firstDifference(String expected, String actual) {
  final expectedLines = const LineSplitter().convert(expected);
  final actualLines = const LineSplitter().convert(actual);
  final limit = expectedLines.length < actualLines.length
      ? expectedLines.length
      : actualLines.length;
  for (var index = 0; index < limit; index++) {
    if (expectedLines[index] != actualLines[index]) {
      return 'line ${index + 1}:\n'
          '  expected: ${expectedLines[index]}\n'
          '  actual:   ${actualLines[index]}';
    }
  }
  return 'line count differs: expected ${expectedLines.length}, '
      'actual ${actualLines.length}';
}

class _Options {
  final String inputPath;
  final String? outputPath;
  final String? verifyPath;

  const _Options({
    required this.inputPath,
    this.outputPath,
    this.verifyPath,
  });
}

_Options? _parseArguments(List<String> arguments) {
  String? input;
  String? output;
  String? verify;

  for (var index = 0; index < arguments.length; index++) {
    final argument = arguments[index];
    switch (argument) {
      case '--output':
        if (index + 1 >= arguments.length) {
          stderr.writeln('--output requires a path');
          return null;
        }
        output = arguments[++index];
      case '--verify':
        if (index + 1 >= arguments.length) {
          stderr.writeln('--verify requires a path');
          return null;
        }
        verify = arguments[++index];
      default:
        if (argument.startsWith('--')) {
          stderr.writeln('unknown option: $argument');
          return null;
        }
        if (input != null) {
          stderr.writeln('unexpected extra argument: $argument');
          return null;
        }
        input = argument;
    }
  }

  if (input == null) {
    stderr.writeln('missing <input>');
    return null;
  }
  if (output != null && verify != null) {
    stderr.writeln('--output and --verify are mutually exclusive');
    return null;
  }
  return _Options(inputPath: input, outputPath: output, verifyPath: verify);
}
