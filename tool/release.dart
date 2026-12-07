#!/usr/bin/env dart
// Release archiver: cuts versioned releases into releases/ in the shape
// hyperion's REST API expects, and verifies the archive's integrity.
//
// Usage:
//   dart run tool/release.dart cut --version 1.1.0 --changes "One." "Two."
//   dart run tool/release.dart verify [--hyperion-lint]
//   dart run tool/release.dart list
//
// The manifest is written through a temp file and renamed, so an interrupted
// cut cannot leave releases.json truncated.

import 'dart:io';

import 'src/release/manifest.dart';
import 'src/release/packager.dart';
import 'src/release/semantic_version.dart';
import 'src/release/verifier.dart';

const String appId = 'slide';
const String defaultPlatform = 'linux';
const String defaultLabel = 'portable';
const String minimumOs = 'Ubuntu 22.04';

const String _usage = '''
release.dart - versioned release archiver (hyperion-shaped)

Usage:
  dart run tool/release.dart <command> [options]

Commands:
  cut       build, package and record a new release
  verify    check the archive's integrity
  list      print every recorded release

cut options:
  --version <x.y.z>      required; semantic version, pre-release suffix allowed
  --changes <text>...    changelog sentences; repeatable
  --platform <name>      default: linux
  --label <name>         artifact label, default: portable
  --skip-build           reuse the existing build/linux/x64/release/bundle
  --dry-run              print the plan without touching any file

verify options:
  --hyperion-lint        also assert hyperion field names, enums and size limit

Exit codes:
  0  success
  1  usage error
  2  precondition failed (missing bundle, bad version, unreadable manifest)
  3  verification found problems
''';

void main(List<String> arguments) {
  exit(_run(arguments));
}

int _run(List<String> arguments) {
  if (arguments.isEmpty ||
      arguments.first == '--help' ||
      arguments.first == '-h') {
    stdout.write(_usage);
    return arguments.isEmpty ? 1 : 0;
  }

  final repositoryRoot = _findRepositoryRoot();
  if (repositoryRoot == null) {
    stderr.writeln('could not locate the repository root (no pubspec.yaml)');
    return 2;
  }

  final command = arguments.first;
  final rest = arguments.skip(1).toList();

  try {
    switch (command) {
      case 'cut':
        return _cut(repositoryRoot, rest);
      case 'verify':
        return _verify(repositoryRoot, rest);
      case 'list':
        return _list(repositoryRoot, rest);
      default:
        stderr.writeln('unknown command: $command');
        stderr.write(_usage);
        return 1;
    }
  } on ReleaseToolException catch (error) {
    stderr.writeln(error.message);
    return 2;
  } on FormatException catch (error) {
    stderr.writeln('malformed input: ${error.message}');
    return 2;
  }
}

int _cut(Directory root, List<String> arguments) {
  final options = _CutOptions.parse(arguments);
  if (options == null) return 1;

  final version = SemanticVersion.tryParse(options.version);
  if (version == null) {
    stderr.writeln('not a semantic version: ${options.version}');
    return 2;
  }

  final manifestFile = File('${root.path}/releases/releases.json');
  final manifest = ReleaseManifest.read(manifestFile);

  final duplicate = manifest.releases.any(
    (release) =>
        release.version == options.version &&
        release.platform == options.platform,
  );
  if (duplicate) {
    stderr.writeln(
      'release already recorded: ${options.platform}/${options.version}',
    );
    return 2;
  }

  if (manifest.releases.isNotEmpty) {
    final latest = manifest.releases.last;
    final latestVersion = SemanticVersion.tryParse(latest.version);
    if (latestVersion != null && version.compareTo(latestVersion) <= 0) {
      stderr.writeln(
        'version ${options.version} does not advance past ${latest.version}',
      );
      return 2;
    }
  }

  final changelog = options.changes.isEmpty
      ? ['Release ${options.version}.']
      : options.changes;

  final artifactRelativePath =
      'releases/v${options.version}/slide-${options.version}-'
      '${options.platform}-x64.tar.gz';

  if (options.dryRun) {
    stdout.writeln('plan for ${options.platform}/${options.version}');
    stdout.writeln('  bump pubspec version to ${options.version}+<next build>');
    stdout.writeln(
      options.skipBuild
          ? '  reuse existing ${ArtifactPackager.bundleRelativePath}'
          : '  run flutter build linux --release',
    );
    stdout.writeln('  package $artifactRelativePath');
    stdout.writeln('  append to releases/releases.json');
    stdout.writeln('  prepend CHANGELOG.md section with:');
    for (final entry in changelog) {
      stdout.writeln('    $entry');
    }
    stdout.writeln('nothing written (--dry-run)');
    return 0;
  }

  final pubspec = PubspecVersion(file: File('${root.path}/pubspec.yaml'));
  final written = pubspec.write(options.version);
  stdout.writeln('pubspec version: $written');

  if (!options.skipBuild) {
    stdout.writeln('building linux release');
    final build = Process.runSync(
      'flutter',
      const ['build', 'linux', '--release'],
      workingDirectory: root.path,
    );
    if (build.exitCode != 0) {
      stderr.writeln('flutter build failed:');
      stderr.writeln(build.stdout);
      stderr.writeln(build.stderr);
      return 2;
    }
  }

  final packager = ArtifactPackager(repositoryRoot: root);
  final artifact = packager.pack(
    version: options.version,
    destination: File('${root.path}/$artifactRelativePath'),
  );
  stdout.writeln(
    'packaged ${artifact.entryCount} files, ${formatBytes(artifact.sizeBytes)}',
  );
  if (artifact.sizeBytes > HyperionSchema.maxArtifactBytes) {
    stdout.writeln(
      'warning: artifact exceeds the hyperion '
      '${formatBytes(HyperionSchema.maxArtifactBytes)} bucket limit',
    );
  }

  final entry = ReleaseEntry(
    appId: appId,
    platform: options.platform,
    version: options.version,
    releaseDate: DateTime.now().toUtc(),
    minOs: options.platform == 'linux' ? minimumOs : null,
    changelog: changelog,
    downloads: [
      ReleaseDownload(
        label: options.label,
        path: artifactRelativePath,
        sizeBytes: artifact.sizeBytes,
        checksumSha256: artifact.checksumSha256,
      ),
    ],
  );

  manifest.withAppended(entry).writeAtomic(manifestFile);
  stdout.writeln('recorded in releases/releases.json');

  ChangelogWriter(file: File('${root.path}/CHANGELOG.md')).prepend(
    version: options.version,
    date: entry.releaseDate,
    entries: changelog,
  );
  stdout.writeln('prepended CHANGELOG.md');
  stdout.writeln('sha256 ${artifact.checksumSha256}');
  return 0;
}

int _verify(Directory root, List<String> arguments) {
  var hyperionLint = false;
  for (final argument in arguments) {
    if (argument == '--hyperion-lint') {
      hyperionLint = true;
    } else {
      stderr.writeln('unknown verify option: $argument');
      return 1;
    }
  }

  final report = ReleaseVerifier(
    repositoryRoot: root,
    manifestFile: File('${root.path}/releases/releases.json'),
  ).verify(hyperionLint: hyperionLint);

  for (final note in report.notes) {
    stdout.writeln('note: $note');
  }
  stdout.writeln(
    'checked ${report.releasesChecked} releases, '
    '${report.artifactsChecked} artifacts',
  );

  if (report.passed) {
    stdout.writeln('verify OK');
    return 0;
  }

  for (final failure in report.failures) {
    stderr.writeln('fail: $failure');
  }
  if (report.manifestUnreadable) {
    stderr.writeln('manifest could not be read; nothing was verified');
    return 2;
  }
  stderr.writeln('verify FAILED with ${report.failures.length} problems');
  return 3;
}

int _list(Directory root, List<String> arguments) {
  if (arguments.isNotEmpty) {
    stderr.writeln('list takes no options');
    return 1;
  }

  final manifestFile = File('${root.path}/releases/releases.json');
  final manifest = ReleaseManifest.read(manifestFile);

  if (manifest.releases.isEmpty) {
    stdout.writeln('no releases recorded');
    return 0;
  }

  stdout.writeln(
    _row('VERSION', 'PLATFORM', 'DATE', 'SIZE', 'SHA256', 'CHANGES'),
  );
  for (final release in manifest.releases) {
    final digest = release.downloads.isEmpty
        ? '-'
        : release.downloads.first.checksumSha256.substring(0, 12);
    stdout.writeln(
      _row(
        release.version,
        release.platform,
        release.releaseDate.toIso8601String().split('T').first,
        formatBytes(release.totalSizeBytes),
        digest,
        release.changelog.length.toString(),
      ),
    );
  }
  return 0;
}

String _row(
  String version,
  String platform,
  String date,
  String size,
  String digest,
  String changes,
) =>
    '${version.padRight(14)}${platform.padRight(10)}${date.padRight(12)}'
    '${size.padLeft(10)}  ${digest.padRight(14)}${changes.padLeft(7)}';

Directory? _findRepositoryRoot() {
  var directory = Directory.current;
  for (var depth = 0; depth < 6; depth++) {
    if (File('${directory.path}/pubspec.yaml').existsSync()) return directory;
    final parent = directory.parent;
    if (parent.path == directory.path) break;
    directory = parent;
  }
  return null;
}

class _CutOptions {
  final String version;
  final List<String> changes;
  final String platform;
  final String label;
  final bool skipBuild;
  final bool dryRun;

  const _CutOptions({
    required this.version,
    required this.changes,
    required this.platform,
    required this.label,
    required this.skipBuild,
    required this.dryRun,
  });

  static _CutOptions? parse(List<String> arguments) {
    String? version;
    final changes = <String>[];
    var platform = defaultPlatform;
    var label = defaultLabel;
    var skipBuild = false;
    var dryRun = false;

    for (var index = 0; index < arguments.length; index++) {
      final argument = arguments[index];
      switch (argument) {
        case '--version':
          if (index + 1 >= arguments.length) {
            stderr.writeln('--version requires a value');
            return null;
          }
          version = arguments[++index];
        case '--changes':
          while (index + 1 < arguments.length &&
              !arguments[index + 1].startsWith('--')) {
            changes.add(arguments[++index]);
          }
          if (changes.isEmpty) {
            stderr.writeln('--changes requires at least one sentence');
            return null;
          }
        case '--platform':
          if (index + 1 >= arguments.length) {
            stderr.writeln('--platform requires a value');
            return null;
          }
          platform = arguments[++index];
        case '--label':
          if (index + 1 >= arguments.length) {
            stderr.writeln('--label requires a value');
            return null;
          }
          label = arguments[++index];
        case '--skip-build':
          skipBuild = true;
        case '--dry-run':
          dryRun = true;
        default:
          stderr.writeln('unknown cut option: $argument');
          return null;
      }
    }

    if (version == null) {
      stderr.writeln('cut requires --version');
      return null;
    }

    return _CutOptions(
      version: version,
      changes: changes,
      platform: platform,
      label: label,
      skipBuild: skipBuild,
      dryRun: dryRun,
    );
  }
}
