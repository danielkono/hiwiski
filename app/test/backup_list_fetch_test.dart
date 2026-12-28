import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/data/admin/admin_repository.dart';

import 'support/fakes.dart';

/// **The backups are fetched whenever they are shown.** Kept, a tab open since the
/// evening showed that list after the night's scheduled backup, its "next" in the
/// past, and after a restore without the backup made before it.
void main() {
  test('shown again, the list is asked for again', () async {
    final server = _Backups();
    final api = HiwiskiApi(tokens: NoTokens(), baseUrl: 'http://hiwiski.test');
    api.dio.httpClientAdapter = server;
    final admin = AdminRepository(api, localTrash: null);

    await admin.watchBackups().first;
    await admin.watchBackups().first;

    expect(server.asked, equals(2));
  });
}

class _Backups implements HttpClientAdapter {
  int asked = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'GET' && options.path.endsWith('/admin/backups')) {
      asked++;
      return .fromString(
        jsonEncode({
          'backups': <Object>[],
          'status': {'directory': '/data/backup', 'passwordSet': true},
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return .fromString('', 404);
  }

  @override
  void close({bool force = false}) {}
}
