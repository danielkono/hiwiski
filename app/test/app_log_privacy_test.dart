import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/core/api/hiwiski_failure.dart';
import 'package:hiwiski/core/common/app_log.dart';
import 'package:hiwiski/core/common/log_record.dart';
import 'package:hiwiski/core/storage/app_log_recorder.dart';
import 'package:hiwiski/core/storage/log_files.dart';
import 'package:hiwiski/core/storage/log_privacy.dart';

import 'support/fakes.dart';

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

  group('a request in the log', () {
    late AppLogRecorder log;

    setUp(() {
      log = AppLogRecorder(
        files: MemoryLogFiles(),
        engine: .app,
        settings: const AppLogSettings(enabled: true),
      );
      AppLog.attach(log);
    });
    tearDown(() => AppLog.attach(null));

    Future<List<Map<String, Object?>>> requests() async => [
      for (final entry in await log.read())
        if (entry.event == 'http.request') entry.fields,
    ];

    test(
      'names the path within the API, not the path of the address',
      () async {
        // Behind a reverse proxy the server may sit under a path that names the family.
        for (final base in [
          'https://nas.example.org/familie-berger',
          'https://nas.example.org/familie-berger/',
        ]) {
          final api = HiwiskiApi(tokens: NoTokens(), baseUrl: base)
            ..dio.httpClientAdapter = _Answer({'lines': <String>[]});
          await HiwiskiApi.run(() => api.admin.getLogs());
        }

        final paths = (await requests()).map((fields) => fields['path']);
        expect(paths, equals(['/api/v1/admin/logs', '/api/v1/admin/logs']));
      },
    );

    test('is there when it never left the device', () async {
      final api = HiwiskiApi(tokens: NoTokens(), baseUrl: '')
        ..dio.httpClientAdapter = _Answer({'lines': <String>[]});
      final call = HiwiskiApi.run(() => api.admin.getLogs());

      await expectLater(
        call,
        throwsA(
          isA<HiwiskiFailure>().having((f) => f.isNetwork, 'offline', true),
        ),
      );
      final request = (await requests()).single;
      expect(request['path'], equals('/api/v1/admin/logs'));
      expect(request['failure'], equals('connectionError'));
    });

    test(
      'an answer that cannot be read is the server\'s, not the device\'s',
      () async {
        // A server of another kind at the address: it answers, but not with this API.
        final api = HiwiskiApi(tokens: NoTokens(), baseUrl: 'http://router.lan')
          ..dio.httpClientAdapter = _Answer({'firmware': '7.57'});
        final call = HiwiskiApi.run(() => api.admin.getLogs());

        await expectLater(
          call,
          throwsA(
            isA<HiwiskiFailure>().having(
              (f) => f.code,
              'code',
              FailureCodes.serverError,
            ),
          ),
        );
        final unreadable = (await log.read()).where(
          (entry) => entry.event == 'answer not readable',
        );
        expect(unreadable, hasLength(1));
        expect(unreadable.single.kind, equals(LogKind.error.name));
      },
    );
  });
}

/// Answers every request with [body], as JSON.
class _Answer implements HttpClientAdapter {
  _Answer(this.body);

  final Object body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => .fromString(
    jsonEncode(body),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}
