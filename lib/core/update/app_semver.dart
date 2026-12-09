/// Semantic version with `major.minor.patch` components for update comparison.
class AppSemver implements Comparable<AppSemver> {
  const AppSemver(this.major, this.minor, this.patch);

  static final RegExp _pattern = RegExp(
    r'^v?(\d+)\.(\d+)\.(\d+)(?:\+[0-9A-Za-z.-]+)?$',
  );

  final int major;
  final int minor;
  final int patch;

  /// Parses [raw] such as `v1.2.3`, `1.2.3`, or `1.2.3+4`.
  ///
  /// Returns `null` for pre-release tags (containing `-` before build
  /// metadata) or malformed strings.
  static AppSemver? tryParse(String raw) {
    final match = _pattern.firstMatch(raw.trim());
    if (match == null) return null;
    final major = int.tryParse(match.group(1)!);
    final minor = int.tryParse(match.group(2)!);
    final patch = int.tryParse(match.group(3)!);
    if (major == null || minor == null || patch == null) return null;
    return AppSemver(major, minor, patch);
  }

  @override
  int compareTo(AppSemver other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    return patch.compareTo(other.patch);
  }

  bool operator <(AppSemver other) => compareTo(other) < 0;

  bool operator >(AppSemver other) => compareTo(other) > 0;

  bool operator <=(AppSemver other) => compareTo(other) <= 0;

  bool operator >=(AppSemver other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSemver &&
          major == other.major &&
          minor == other.minor &&
          patch == other.patch;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}
