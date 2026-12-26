import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/core/api/hiwiski_failure.dart';
import 'package:hiwiski/core/common/app_log.dart';
import 'package:hiwiski/core/common/log_record.dart';
import 'package:hiwiski/core/storage/app_log_recorder.dart';
import 'package:hiwiski/core/storage/log_files.dart';
import 'package:hiwiski/core/storage/log_privacy.dart';

/// **Nothing the family wrote gets into the app log** — not through an exception's
/// text, a request's path, a field's value or the server's address.
void main() {
  group('an error keeps its type and loses its content', () {
    test('a database error names neither statement nor values', () {
      final message = scrubMessage(
        'SqliteException(2067): while executing, UNIQUE constraint failed: '
        'todos.id, constraint failed (code 2067)\n'
        '  Causing statement: INSERT INTO todos (title) VALUES (?), '
        'parameters: Buy milk for Anna',
      );
      expect(message, contains('UNIQUE constraint failed'));
      expect(message, isNot(contains('Causing statement')));
      expect(message, isNot(contains('Anna')));
    });

    test('quoted text, paths, addresses and e-mail addresses are replaced', () {
      final message = scrubMessage(
        'FileSystemException: Cannot open file, path = '
        "'/var/mobile/Containers/Data/Birthday Anna.jpg' (OS Error: 2) "
        'for "Anna\'s list", anna@example.org, http://nas.local:8080/api, '
        'address = 192.168.1.20, port = 8080, host: nas.fritz.box',
      );
      for (final secret in [
        'Birthday',
        'Anna',
        'anna@example.org',
        'nas.local',
        '192.168.1.20',
        'nas.fritz.box',
        '/var/mobile',
      ]) {
        expect(message, isNot(contains(secret)), reason: secret);
      }
      expect(message, startsWith('FileSystemException: Cannot open file'));
    });

    test('a server failure keeps its code, never the values of its params', () {
      final described = describeError(
        const HiwiskiFailure(
          code: FailureCodes.backupOtherFamily,
          params: {FailureCodes.paramFamilyName: 'Berger'},
          correlationId: 'c0ffee',
          status: 409,
        ),
        null,
      );
      expect(described, containsPair('code', FailureCodes.backupOtherFamily));
      expect(described, containsPair('correlation', 'c0ffee'));
      expect(described, containsPair('params', [FailureCodes.paramFamilyName]));
      expect('$described', isNot(contains('Berger')));
    });

    test('a network error names its kind, not the server', () {
      final described = describeError(
        DioException(
          requestOptions: RequestOptions(path: 'http://nas.local:8080/x'),
          type: .connectionError,
          error: SocketException('Connection refused', address: .loopbackIPv4),
        ),
        null,
      );
      expect(described, containsPair('dio', 'connectionError'));
      expect(described, containsPair('cause', 'SocketException'));
      expect('$described', isNot(contains('nas.local')));
      expect('$described', isNot(contains('127.0.0.1')));
    });

    test('a type error keeps the types it names', () {
      Object? error;
      try {
        (null as dynamic) as String;
      } on TypeError catch (caught) {
        error = caught;
      }
      final message = describeError(error ?? '', null)['message'];
      expect('$message', contains("'String'"));
    });

    test('the stack names code locations and no addresses', () {
      final frames = stackFrames(
        StackTrace.fromString(
          '#0      SyncEngine._push (package:hiwiski/core/sync/sync_engine.dart:540:7)\n'
          '#1      main (http://nas.local:8080/main.dart.js:12:3)\n',
        ),
      );
      expect(
        frames.first,
        contains('package:hiwiski/core/sync/sync_engine.dart'),
      );
      expect(frames.last, isNot(contains('nas.local')));
    });
  });

  test('a field is written as its type when it could carry text', () {
    expect(safeValue(3), equals(3));
    expect(safeValue(LogKind.sync), equals('sync'));
    expect(safeValue(const Duration(seconds: 2)), equals(2000));
    expect(
      '${safeValue(Uri.parse('http://nas.local'))}',
      isNot(contains('nas')),
    );
    expect('${safeValue('x' * 500)}', hasLength(121));
  });

  test("a request's path keeps the API's words and nothing it carried", () {
    expect(
      HiwiskiApi.pathPattern(
        '/api/v1/images/0b7a3c2e-9f00-4c4e-9a43-2a1b5b8f6d11/thumbnail',
      ),
      equals('/api/v1/images/{}/thumbnail'),
    );
    expect(
      HiwiskiApi.pathPattern('/api/v1/invitations/abcdefg/redeem'),
      equals('/api/v1/invitations/{}/redeem'),
    );
    expect(
      HiwiskiApi.pathPattern('/api/v1/boards/Zx9k_Q/content'),
      equals('/api/v1/boards/{}/content'),
    );
    expect(
      HiwiskiApi.pathPattern('/api/v1/sync/pull'),
      equals('/api/v1/sync/pull'),
    );
  });

  test("the server's address is named by its kind", () {
    expect(serverKind('https://nas.local'), equals('https-lan'));
    expect(serverKind('http://192.168.178.20:8080'), equals('http-lan'));
    expect(serverKind('http://nas:8080'), equals('http-lan'));
    expect(serverKind('https://[fd00::12]:8443'), equals('https-lan'));
    expect(serverKind('https://hiwiski.example.org'), equals('https-public'));
    expect(serverKind('https://[2001:db8::1]'), equals('https-public'));
    expect(serverKind(''), equals('none'));
  });

  group('an error shown on screen', () {
    late MemoryLogFiles files;
    late AppLogRecorder log;

    setUp(() {
      files = MemoryLogFiles();
      log = AppLogRecorder(
        files: files,
        engine: .app,
        settings: const AppLogSettings(enabled: true),
      );
      AppLog.attach(log);
    });
    tearDown(() => AppLog.attach(null));

    test('names the reference of its entry, recorded once', () async {
      final error = StateError('database is locked');
      final where = AppLog.error('provider failed', error, StackTrace.current);
      final shown = HiwiskiFailure.from(error);
      final again = HiwiskiFailure.from(error);

      expect(shown.code, equals(FailureCodes.deviceError));
      expect(shown.correlationId, equals(where));
      expect(again.correlationId, equals(where));
      final entries = await log.read();
      expect(entries, hasLength(1));
      expect(entries.single.reference, equals(where));
      expect(
        entries.single.error?[LogFormat.errorTypeKey],
        equals('StateError'),
      );
    });

    test('has no reference while errors are not recorded', () {
      AppLog.attach(null);
      expect(HiwiskiFailure.from(StateError('x')).correlationId, isNull);
    });
  });
}
