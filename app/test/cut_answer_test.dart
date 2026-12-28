import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/core/api/hiwiski_failure.dart';
import 'package:hiwiski/core/common/app_log.dart';
import 'package:hiwiski/core/storage/app_log_recorder.dart';
import 'package:hiwiski/core/storage/log_files.dart';

import 'support/fakes.dart';

/// **An answer cut off on its way is a network failure.** A connection that drops
/// after the headers left a JSON answer empty or half: the generated client failed
/// on it, the app log recorded a bug — "answer not readable" — and the member was
/// told the server had failed, where trying again was all it took.
void main() {
  late AppLogRecorder log;

  setUp(() async {
    log = AppLogRecorder(
      files: MemoryLogFiles(),
      engine: .app,
      settings: const AppLogSettings(enabled: true),
      header: const {'version': '2026.1.16'},
    );
    await log.open();
    AppLog.attach(log);
  });
  tearDown(() => AppLog.attach(null));

  Future<HiwiskiFailure> failureOf(String body) async {
    final api = HiwiskiApi(tokens: NoTokens(), baseUrl: 'https://home.example')
      ..dio.httpClientAdapter = _Cut(body);
    try {
      await HiwiskiApi.run(
        () => api.search.getHistory(itemType: 'TODO', itemId: _id),
      );
    } on HiwiskiFailure catch (failure) {
      return failure;
    }
    fail('the cut answer was read');
  }

  Future<List<String>> errors() async => [
    for (final entry in await log.read())
      if (entry.kind == LogKind.error.name) entry.event,
  ];

  test('an empty JSON answer is the network, not a bug', () async {
    final failure = await failureOf('');

    expect(failure.isNetwork, isTrue);
    expect(await errors(), isEmpty);
  });

  test('half a JSON answer is the network as well', () async {
    final failure = await failureOf('{"entries": [{"seq": 1, "at": "2026-12');

    expect(failure.isNetwork, isTrue);
    expect(await errors(), isEmpty);
  });

  test('a whole answer is read as before', () async {
    final api = HiwiskiApi(tokens: NoTokens(), baseUrl: 'https://home.example')
      ..dio.httpClientAdapter = _Cut(
        '{"entries": [], "reachesBack": "2026-09-28T10:00:00Z"}',
      );

    final history = await HiwiskiApi.run(
      () => api.search.getHistory(itemType: 'TODO', itemId: _id),
    );

    expect(history.entries, isEmpty);
  });
}

const _id = '0195f3a0-0000-7000-8000-000000000001';

/// A server whose JSON answer to everything breaks off after [body].
class _Cut implements HttpClientAdapter {
  _Cut(this.body);

  final String body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => .fromString(
    body,
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}
