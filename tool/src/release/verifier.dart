import 'dart:io';

import 'manifest.dart';
import 'packager.dart';
import 'semantic_version.dart';

/// Result of a verification pass: every problem found, not just the first.
class VerificationReport {
  final List<String> failures = [];
  final List<String> notes = [];
  int releasesChecked = 0;
  int artifactsChecked = 0;

  /// Set when the manifest itself could not be parsed. That is a precondition
  /// failure rather than a verification finding, so the CLI maps it to a
  /// different exit code.
  bool manifestUnreadable = false;

  bool get passed => failures.isEmpty;

  void fail(String message) => failures.add(message);

  void note(String message) => notes.add(message);
}

/// Field names hyperion expects in a release document, asserted by
/// `--hyperion-lint` so a schema drift is caught locally instead of by a
/// rejected upload.
class HyperionSchema {
  const HyperionSchema._();

  static const Set<String> releaseFields = {
    'app_id',
    'platform',
    'version',
    'release_date',
    'min_sdk',
    'min_os',
    'changelog',
    'downloads',
  };

  static const Set<String> downloadFields = {
    'label',
    'size_bytes',
    'checksum_sha256',
  };

  /// `path` is local-only: the push script replaces it with the `url` hyperion
  /// returns from the upload endpoint.
  static const Set<String> localOnlyDownloadFields = {'path'};

  static const Set<String> platforms = {'android', 'windows', 'linux'};

  static const Set<String> windowsLabels = {'installer', 'portable', 'zip'};

  static const Set<String> androidLabels = {
    'arm64-v8a',
    'armeabi-v7a',
    'x86_64',
    'universal',
  };

  /// hyperion's storage bucket ceiling; an artifact above this is rejected at
  /// upload time, so the archiver warns while the release is still local.
  static const int maxArtifactBytes = 30 * 1024 * 1024;
}

class ReleaseVerifier {
  const ReleaseVerifier({
    required this.repositoryRoot,
    required this.manifestFile,
  });

  final Directory repositoryRoot;
  final File manifestFile;

  VerificationReport verify({bool hyperionLint = false}) {
    final report = VerificationReport();

    if (!manifestFile.existsSync()) {
      report.note('no manifest at ${_relative(manifestFile.path)}; nothing to verify');
      return report;
    }

    final ReleaseManifest manifest;
    try {
      manifest = ReleaseManifest.decode(manifestFile.readAsStringSync());
    } on FormatException catch (error) {
      report.manifestUnreadable = true;
      report.fail('manifest does not parse: ${error.message}');
      return report;
    }

    report.releasesChecked = manifest.releases.length;
    _checkTimestampsMonotonic(manifest, report);
    _checkVersionsUnique(manifest, report);

    for (final release in manifest.releases) {
      _checkRelease(release, report, hyperionLint: hyperionLint);
    }

    if (hyperionLint) {
      _lintSchema(manifest, report);
    }

    return report;
  }

  void _checkTimestampsMonotonic(
    ReleaseManifest manifest,
    VerificationReport report,
  ) {
    for (var index = 1; index < manifest.releases.length; index++) {
      final previous = manifest.releases[index - 1];
      final current = manifest.releases[index];
      if (!current.releaseDate.isAfter(previous.releaseDate)) {
        report.fail(
          'release_date not monotonic: ${current.version} '
          '(${current.releaseDate.toIso8601String()}) does not follow '
          '${previous.version} (${previous.releaseDate.toIso8601String()})',
        );
      }
    }
  }

  void _checkVersionsUnique(
    ReleaseManifest manifest,
    VerificationReport report,
  ) {
    final seen = <String>{};
    for (final release in manifest.releases) {
      final key = '${release.platform}/${release.version}';
      if (!seen.add(key)) {
        report.fail('duplicate release: $key');
      }
      if (SemanticVersion.tryParse(release.version) == null) {
        report.fail('version is not semver: ${release.version}');
      }
    }
  }

  void _checkRelease(
    ReleaseEntry release,
    VerificationReport report, {
    required bool hyperionLint,
  }) {
    final label = '${release.platform}/${release.version}';

    if (release.changelog.isEmpty) {
      report.fail('$label has an empty changelog');
    }
    for (final entry in release.changelog) {
      if (entry.trim().isEmpty) {
        report.fail('$label has a blank changelog entry');
      }
      if (entry.startsWith('-') || entry.startsWith('*')) {
        report.fail(
          '$label changelog entry carries a bullet prefix: "$entry"; '
          'hyperion renders the list itself',
        );
      }
    }

    if (release.downloads.isEmpty) {
      report.fail('$label has no downloads');
    }

    for (final download in release.downloads) {
      final artifact = File('${repositoryRoot.path}/${download.path}');
      if (!artifact.existsSync()) {
        report.fail('$label artifact missing: ${download.path}');
        continue;
      }
      report.artifactsChecked++;

      final actualSize = artifact.lengthSync();
      if (actualSize != download.sizeBytes) {
        report.fail(
          '$label size mismatch for ${download.label}: '
          'manifest ${download.sizeBytes}, on disk $actualSize',
        );
      }

      final actualDigest = ArtifactPackager.digestOf(artifact);
      if (actualDigest != download.checksumSha256) {
        report.fail(
          '$label sha256 mismatch for ${download.label}: '
          'manifest ${download.checksumSha256}, recomputed $actualDigest',
        );
      }

      if (hyperionLint && actualSize > HyperionSchema.maxArtifactBytes) {
        report.fail(
          '$label artifact ${download.label} is ${formatBytes(actualSize)}, '
          'over the hyperion ${formatBytes(HyperionSchema.maxArtifactBytes)} '
          'bucket limit',
        );
      }
    }
  }

  void _lintSchema(ReleaseManifest manifest, VerificationReport report) {
    for (final release in manifest.releases) {
      final json = release.toJson();
      final label = '${release.platform}/${release.version}';

      final unexpected = json.keys.toSet()
        ..removeAll(HyperionSchema.releaseFields);
      if (unexpected.isNotEmpty) {
        report.fail(
          '$label has fields hyperion does not accept: ${unexpected.join(", ")}',
        );
      }
      final missing = HyperionSchema.releaseFields.difference(json.keys.toSet());
      if (missing.isNotEmpty) {
        report.fail('$label is missing hyperion fields: ${missing.join(", ")}');
      }

      if (!HyperionSchema.platforms.contains(release.platform)) {
        report.fail(
          '$label platform "${release.platform}" is outside the hyperion enum '
          '(${HyperionSchema.platforms.join(", ")})',
        );
      }

      for (final download in release.downloads) {
        final downloadJson = download.toJson();
        final allowed = {
          ...HyperionSchema.downloadFields,
          ...HyperionSchema.localOnlyDownloadFields,
        };
        final extra = downloadJson.keys.toSet()..removeAll(allowed);
        if (extra.isNotEmpty) {
          report.fail(
            '$label download ${download.label} has unexpected fields: '
            '${extra.join(", ")}',
          );
        }
      }

      if (release.platform == 'windows') {
        for (final download in release.downloads) {
          if (!HyperionSchema.windowsLabels.contains(download.label)) {
            report.note(
              '$label windows download label "${download.label}" is outside '
              'the hyperion suggestion list',
            );
          }
        }
      }
    }

    report.note(
      'hyperion lint checked ${manifest.releases.length} release documents',
    );
  }

  String _relative(String absolutePath) {
    final root = repositoryRoot.path;
    return absolutePath.startsWith(root)
        ? absolutePath.substring(root.length + 1)
        : absolutePath;
  }
}
