import 'package:meta/meta.dart';

/// A release's version — `2026.1.16`, also as a candidate's `2026.1.16-rc.5` — to
/// compare an app with its server.
///
/// App and server are released together under one version. A candidate counts as its
/// release: its app is built without the suffix, and the server of a candidate and
/// the app of the same version differ in nothing a member would notice.
@immutable
class ReleaseVersion implements Comparable<ReleaseVersion> {
  const ReleaseVersion(this.year, this.minor, this.patch);

  final int year;
  final int minor;
  final int patch;

  static final _pattern = RegExp(r'^(\d+)\.(\d+)\.(\d+)');

  /// The version in [text], or `null` where there is none to compare: a development
  /// build reports `0.0.0` or nothing, a server run from the sources `dev`.
  static ReleaseVersion? tryParse(String? text) {
    final match = _pattern.firstMatch(text?.trim() ?? '');
    if (match == null) return null;
    final [year, minor, patch] = [
      for (int group = 1; group <= 3; group++)
        int.parse(match.group(group) ?? ''),
    ];
    return year == 0 ? null : ReleaseVersion(year, minor, patch);
  }

  @override
  int compareTo(ReleaseVersion other) =>
      switch ((year.compareTo(other.year), minor.compareTo(other.minor))) {
        (0, 0) => patch.compareTo(other.patch),
        (0, final byMinor) => byMinor,
        (final byYear, _) => byYear,
      };

  bool operator <(ReleaseVersion other) => compareTo(other) < 0;

  @override
  bool operator ==(Object other) =>
      other is ReleaseVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(year, minor, patch);

  @override
  String toString() => '$year.$minor.$patch';
}

/// The server's version where the server is older than the app — `null` where it is
/// not, or where either version is unknown (a development build).
///
/// An older server knows nothing of what the app brings since: a new kind of item is
/// refused there and its changes stay "not applied". Said once, the member knows why.
String? olderServerVersion({required String? app, required String? server}) {
  final (appVersion, serverVersion) = (
    ReleaseVersion.tryParse(app),
    ReleaseVersion.tryParse(server),
  );
  if (appVersion == null || serverVersion == null) return null;
  return serverVersion < appVersion ? server : null;
}

/// The version the server needs at least, where the app is older than that — `null`
/// where it is not, or where either version is unknown.
String? requiredAppVersion({required String? app, required String? minimum}) {
  final (appVersion, minimumVersion) = (
    ReleaseVersion.tryParse(app),
    ReleaseVersion.tryParse(minimum),
  );
  if (appVersion == null || minimumVersion == null) return null;
  return appVersion < minimumVersion ? minimum : null;
}

/// The release that brought pinboards. Their elements and connections are kinds of
/// item an older server does not know: it refused every one, and what was placed
/// stayed on the device alone.
const pinboardsSince = '2026.1.16';

/// Whether a server of version [server] has what came with [since] — `true` where
/// either version is unknown (a development build, a device without a server): an
/// unknown version hides nothing.
bool serverHas({required String? server, required String since}) {
  final (serverVersion, sinceVersion) = (
    ReleaseVersion.tryParse(server),
    ReleaseVersion.tryParse(since),
  );
  if (serverVersion == null || sinceVersion == null) return true;
  return !(serverVersion < sinceVersion);
}
