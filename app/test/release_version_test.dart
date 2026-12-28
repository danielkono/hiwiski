import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/domain/common/release_version.dart';

/// App and server compare their releases; a candidate counts as its release, and a
/// development build compares with nothing.
void main() {
  test('a release and its candidates are the same version', () {
    expect(
      ReleaseVersion.tryParse('2026.1.16-rc.5'),
      equals(ReleaseVersion.tryParse('2026.1.16')),
    );
  });

  test('versions compare part by part, not as text', () {
    final versions = [
      '2026.1.9',
      '2026.1.16',
      '2026.2.0',
      '2025.12.40',
    ].map(ReleaseVersion.tryParse).nonNulls.toList()..sort();
    expect(
      versions.map((v) => '$v'),
      equals(['2025.12.40', '2026.1.9', '2026.1.16', '2026.2.0']),
    );
  });

  test('what a development build reports is no version', () {
    for (final text in ['', '0.0.0', 'dev', null]) {
      expect(ReleaseVersion.tryParse(text), isNull, reason: '$text');
    }
  });

  test('an older server is named, a newer or equal one is not', () {
    expect(
      olderServerVersion(app: '2026.1.16', server: '2026.1.15'),
      equals('2026.1.15'),
    );
    expect(
      olderServerVersion(app: '2026.1.16', server: '2026.1.16-rc.2'),
      isNull,
    );
    expect(olderServerVersion(app: '2026.1.15', server: '2026.1.16'), isNull);
    expect(olderServerVersion(app: '0.0.0', server: '2026.1.15'), isNull);
  });

  test('what came with a release is had from it on, or where unknown', () {
    expect(serverHas(server: '2026.1.15', since: '2026.1.16'), isFalse);
    expect(serverHas(server: '2026.1.16-rc.1', since: '2026.1.16'), isTrue);
    expect(serverHas(server: '2026.2.0', since: '2026.1.16'), isTrue);
    expect(serverHas(server: null, since: '2026.1.16'), isTrue);
    expect(serverHas(server: '0.0.0', since: '2026.1.16'), isTrue);
  });

  test('the version an older app needs is named', () {
    expect(
      requiredAppVersion(app: '2026.1.16', minimum: '2026.2.0'),
      equals('2026.2.0'),
    );
    expect(requiredAppVersion(app: '2026.1.16', minimum: '2026.1.0'), isNull);
    expect(requiredAppVersion(app: '', minimum: '2026.2.0'), isNull);
  });
}
