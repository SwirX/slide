import 'dart:convert';
import 'dart:io';

/// One artifact attached to a release, mirroring a hyperion `downloads[]` entry.
class ReleaseDownload {
  final String label;
  final String path;
  final int sizeBytes;
  final String checksumSha256;

  const ReleaseDownload({
    required this.label,
    required this.path,
    required this.sizeBytes,
    required this.checksumSha256,
  });

  Map<String, dynamic> toJson() => {
        'label': label,
        'path': path,
        'size_bytes': sizeBytes,
        'checksum_sha256': checksumSha256,
      };

  factory ReleaseDownload.fromJson(Map<String, dynamic> json) {
    final label = json['label'];
    final path = json['path'];
    final sizeBytes = json['size_bytes'];
    final checksum = json['checksum_sha256'];
    if (label is! String || path is! String) {
      throw const FormatException('download.label and download.path required');
    }
    if (sizeBytes is! int) {
      throw const FormatException('download.size_bytes must be an integer');
    }
    if (checksum is! String || checksum.length != 64) {
      throw const FormatException(
        'download.checksum_sha256 must be 64 hex characters',
      );
    }
    return ReleaseDownload(
      label: label,
      path: path,
      sizeBytes: sizeBytes,
      checksumSha256: checksum,
    );
  }
}

/// One release, field-for-field compatible with the hyperion release document.
///
/// `path` inside each download is repository-relative; the push script swaps it
/// for the uploaded `url` hyperion returns, which is why the local manifest
/// keeps both concepts in one place.
class ReleaseEntry {
  final String appId;
  final String platform;
  final String version;
  final DateTime releaseDate;
  final int? minSdk;
  final String? minOs;
  final List<String> changelog;
  final List<ReleaseDownload> downloads;

  const ReleaseEntry({
    required this.appId,
    required this.platform,
    required this.version,
    required this.releaseDate,
    required this.changelog,
    required this.downloads,
    this.minSdk,
    this.minOs,
  });

  int get totalSizeBytes =>
      downloads.fold(0, (sum, download) => sum + download.sizeBytes);

  Map<String, dynamic> toJson() => {
        'app_id': appId,
        'platform': platform,
        'version': version,
        'release_date': releaseDate.toUtc().toIso8601String(),
        'min_sdk': minSdk,
        'min_os': minOs,
        'changelog': changelog,
        'downloads': [for (final download in downloads) download.toJson()],
      };

  factory ReleaseEntry.fromJson(Map<String, dynamic> json) {
    final appId = json['app_id'];
    final platform = json['platform'];
    final version = json['version'];
    final releaseDate = json['release_date'];
    if (appId is! String || platform is! String || version is! String) {
      throw const FormatException(
        'app_id, platform and version are required strings',
      );
    }
    if (releaseDate is! String) {
      throw const FormatException('release_date must be an ISO-8601 string');
    }
    final parsedDate = DateTime.tryParse(releaseDate);
    if (parsedDate == null) {
      throw FormatException('release_date is not ISO-8601: $releaseDate');
    }
    final changelog = json['changelog'];
    if (changelog is! List || changelog.any((entry) => entry is! String)) {
      throw const FormatException('changelog must be a list of strings');
    }
    final downloads = json['downloads'];
    if (downloads is! List) {
      throw const FormatException('downloads must be a list');
    }
    return ReleaseEntry(
      appId: appId,
      platform: platform,
      version: version,
      releaseDate: parsedDate,
      minSdk: json['min_sdk'] as int?,
      minOs: json['min_os'] as String?,
      changelog: changelog.cast<String>(),
      downloads: [
        for (final download in downloads)
          ReleaseDownload.fromJson(Map<String, dynamic>.from(download as Map)),
      ],
    );
  }
}

/// The `releases/releases.json` document.
class ReleaseManifest {
  static const String schemaVersion = 'slide-releases-1';

  final List<ReleaseEntry> releases;

  const ReleaseManifest({required this.releases});

  ReleaseManifest withAppended(ReleaseEntry entry) =>
      ReleaseManifest(releases: [...releases, entry]);

  Map<String, dynamic> toJson() => {
        'schema': schemaVersion,
        'releases': [for (final release in releases) release.toJson()],
      };

  String encode() => '${const JsonEncoder.withIndent('  ').convert(toJson())}\n';

  factory ReleaseManifest.empty() => const ReleaseManifest(releases: []);

  factory ReleaseManifest.decode(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('releases.json must be a JSON object');
    }
    final releases = decoded['releases'];
    if (releases is! List) {
      throw const FormatException('releases.json needs a releases array');
    }
    return ReleaseManifest(
      releases: [
        for (final release in releases)
          ReleaseEntry.fromJson(Map<String, dynamic>.from(release as Map)),
      ],
    );
  }

  static ReleaseManifest read(File file) {
    if (!file.existsSync()) return ReleaseManifest.empty();
    return ReleaseManifest.decode(file.readAsStringSync());
  }

  /// Writes through a sibling temp file and renames, so a crash mid-write
  /// cannot leave a truncated manifest behind. Same idiom as
  /// `lib/core/services/pdf_service.dart`.
  void writeAtomic(File destination) {
    destination.parent.createSync(recursive: true);
    final temp = File('${destination.path}.tmp');
    temp.writeAsStringSync(encode(), flush: true);
    temp.renameSync(destination.path);
  }
}
