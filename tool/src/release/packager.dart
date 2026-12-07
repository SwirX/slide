import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

/// Builds the release tarball and reports its size and digest.
class ArtifactPackager {
  const ArtifactPackager({required this.repositoryRoot});

  final Directory repositoryRoot;

  static const String bundleRelativePath = 'build/linux/x64/release/bundle';

  Directory get bundleDirectory =>
      Directory('${repositoryRoot.path}/$bundleRelativePath');

  /// Packs `build/linux/x64/release/bundle` into a gzipped tar.
  ///
  /// Entry names are prefixed with `slide-<version>/` so extracting does not
  /// scatter files into the current directory, and sorted so two packs of the
  /// same tree produce the same bytes.
  ArtifactDescriptor pack({
    required String version,
    required File destination,
  }) {
    if (!bundleDirectory.existsSync()) {
      throw ReleaseToolException(
        'release bundle missing at $bundleRelativePath; '
        'run flutter build linux --release first',
      );
    }

    final archive = Archive();
    final entries = bundleDirectory
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

    if (entries.isEmpty) {
      throw ReleaseToolException('release bundle is empty');
    }

    final rootPrefix = 'slide-$version';
    for (final file in entries) {
      final relative = file.path.substring(bundleDirectory.path.length + 1);
      final bytes = file.readAsBytesSync();
      archive.addFile(
        ArchiveFile('$rootPrefix/$relative', bytes.length, bytes),
      );
    }

    final tarBytes = TarEncoder().encodeBytes(archive);
    final gzipBytes = GZipEncoder().encodeBytes(tarBytes);

    destination.parent.createSync(recursive: true);
    final temp = File('${destination.path}.tmp');
    temp.writeAsBytesSync(gzipBytes, flush: true);
    temp.renameSync(destination.path);

    return ArtifactDescriptor(
      file: destination,
      sizeBytes: gzipBytes.length,
      checksumSha256: sha256.convert(gzipBytes).toString(),
      entryCount: entries.length,
    );
  }

  static String digestOf(File file) =>
      sha256.convert(file.readAsBytesSync()).toString();
}

class ArtifactDescriptor {
  final File file;
  final int sizeBytes;
  final String checksumSha256;
  final int entryCount;

  const ArtifactDescriptor({
    required this.file,
    required this.sizeBytes,
    required this.checksumSha256,
    required this.entryCount,
  });
}

/// Reads and rewrites the `version:` line in pubspec.yaml.
///
/// Edits the line in place rather than round-tripping through a YAML writer,
/// which would reformat and strip the file's comments.
class PubspecVersion {
  const PubspecVersion({required this.file});

  final File file;

  static final RegExp _versionLine = RegExp(r'^version:\s*(\S+)\s*$', multiLine: true);

  String read() {
    final match = _versionLine.firstMatch(file.readAsStringSync());
    if (match == null) {
      throw ReleaseToolException('pubspec.yaml has no version: line');
    }
    return match.group(1)!;
  }

  /// Preserves the `+build` suffix, incrementing it so platform stores that key
  /// on build number see a strictly increasing value.
  String write(String version) {
    final source = file.readAsStringSync();
    final current = read();
    final buildNumber = current.contains('+')
        ? int.tryParse(current.split('+').last) ?? 0
        : 0;
    final next = '$version+${buildNumber + 1}';
    final updated = source.replaceFirst(_versionLine, 'version: $next');
    final temp = File('${file.path}.tmp');
    temp.writeAsStringSync(updated, flush: true);
    temp.renameSync(file.path);
    return next;
  }
}

/// Prepends a release section to CHANGELOG.md, creating the file when absent.
class ChangelogWriter {
  const ChangelogWriter({required this.file});

  final File file;

  void prepend({
    required String version,
    required DateTime date,
    required List<String> entries,
  }) {
    final formattedDate = date.toUtc().toIso8601String().split('T').first;
    final section = StringBuffer('## $version - $formattedDate\n\n');
    for (final entry in entries) {
      section.writeln('- $entry');
    }
    section.writeln();

    if (!file.existsSync()) {
      file.writeAsStringSync('# Changelog\n\n$section');
      return;
    }

    final existing = file.readAsStringSync();
    const header = '# Changelog';
    final updated = existing.startsWith(header)
        ? existing.replaceFirst(
            header,
            '$header\n\n${section.toString().trimRight()}\n',
          )
        : '# Changelog\n\n$section$existing';

    final temp = File('${file.path}.tmp');
    temp.writeAsStringSync(updated, flush: true);
    temp.renameSync(file.path);
  }
}

class ReleaseToolException implements Exception {
  final String message;

  const ReleaseToolException(this.message);

  @override
  String toString() => message;
}

/// Formats bytes for terminal output without pulling in a formatting package.
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB'];
  var value = bytes / 1024;
  var unitIndex = 0;
  while (value >= 1024 && unitIndex < units.length - 1) {
    value /= 1024;
    unitIndex++;
  }
  return '${value.toStringAsFixed(1)} ${units[unitIndex]}';
}

/// Pretty JSON for diagnostics printed by the CLI.
String prettyJson(Object? value) =>
    const JsonEncoder.withIndent('  ').convert(value);
