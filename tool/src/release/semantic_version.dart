/// Semantic version parsing limited to what the release archiver needs.
///
/// Written by hand rather than pulled from `pub_semver` because the archiver
/// only needs parse, compare and validate, and a dev-dependency for three
/// operations is not worth the resolution risk.
class SemanticVersion implements Comparable<SemanticVersion> {
  final int major;
  final int minor;
  final int patch;
  final String? preRelease;

  const SemanticVersion({
    required this.major,
    required this.minor,
    required this.patch,
    this.preRelease,
  });

  static final RegExp _pattern = RegExp(
    r'^(\d+)\.(\d+)\.(\d+)(?:-([0-9A-Za-z.-]+))?$',
  );

  static SemanticVersion? tryParse(String source) {
    final match = _pattern.firstMatch(source.trim());
    if (match == null) return null;
    return SemanticVersion(
      major: int.parse(match.group(1)!),
      minor: int.parse(match.group(2)!),
      patch: int.parse(match.group(3)!),
      preRelease: match.group(4),
    );
  }

  static SemanticVersion parse(String source) {
    final parsed = tryParse(source);
    if (parsed == null) {
      throw FormatException('not a semantic version: $source');
    }
    return parsed;
  }

  bool get isPreRelease => preRelease != null;

  @override
  int compareTo(SemanticVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    if (preRelease == other.preRelease) return 0;
    // A pre-release sorts before its own release, per semver precedence.
    if (preRelease == null) return 1;
    if (other.preRelease == null) return -1;
    return preRelease!.compareTo(other.preRelease!);
  }

  @override
  String toString() => preRelease == null
      ? '$major.$minor.$patch'
      : '$major.$minor.$patch-$preRelease';

  @override
  bool operator ==(Object other) =>
      other is SemanticVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch, preRelease);
}
