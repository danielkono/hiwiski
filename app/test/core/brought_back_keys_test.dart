import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fakes.dart';

/// **An item brought back after a restore asks for its old number.** Mentions written
/// since the backup ("#LST-3") lead to it only if the server gives it that number
/// again; a new item has none to ask for.
void main() {
  late HiwiskiDatabase db;
  late _Server server;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final settings = await LocalSettings.open();
    db = HiwiskiDatabase(NativeDatabase.memory());
    server = _Server();
    final api = HiwiskiApi(tokens: NoTokens(), baseUrl: 'http://hiwiski.test')
      ..dio.httpClientAdapter = server;
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        localSettingsProvider.overrideWithValue(settings),
        hiwiskiApiProvider.overrideWithValue(api),
        sessionFrom(signedInAnna),
      ],
    );
    // Synced before: the pull reads the log, no snapshot clears the rows.
    await db.setOwner('anna@http://hiwiski.test');
    await db.setInstanceId('00000000-0000-0000-0000-00000000000a');
    await db.setLastSeq(1);
  });

  tearDown(() {
    container.dispose();
    return db.close();
  });

  Future<void> list(String id, {String? key, int version = 0}) async {
    await db
        .into(db.todoLists)
        .insert(
          TodoListsCompanion.insert(
            id: id,
            ownerId: 'anna',
            name: Value(id),
            entityKey: Value(key),
            version: Value(version),
          ),
        );
    await db
        .into(db.outboxEntries)
        .insert(
          OutboxEntriesCompanion.insert(
            mutationId: 'm-$id',
            entityType: 'TODO_LIST',
            entityId: id,
            op: 'upsert',
            fields: Value(jsonEncode({'name': id})),
            baseVersion: Value(version == 0 ? null : version),
            createdAt: DateTime(2026, 12, 28),
          ),
        );
  }

  test('a creation brought back sends its key, nothing else does', () async {
    // As a restore's bring-back leaves it: the old key, never created anew.
    await list('garden', key: 'LST-3');
    await list('new');
    await list('kept', key: 'LST-1', version: 4);

    await container.read(syncEngineProvider).syncNow();

    expect(server.keys, equals({'garden': 'LST-3', 'new': null, 'kept': null}));
  });
}

/// Applies every push and says which key came with each item.
class _Server implements HttpClientAdapter {
  final keys = <String, String?>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = jsonDecode(jsonEncode(options.data)) as Map<String, dynamic>?;
    if (options.path.endsWith('/api/v1/sync/push')) {
      final mutations = (body!['mutations'] as List).cast<Map>();
      for (final mutation in mutations) {
        keys[mutation['entityId'] as String] = mutation['entityKey'] as String?;
      }
      return _json({
        'results': [
          for (final mutation in mutations)
            {
              'mutationId': mutation['mutationId'],
              'status': 'applied',
              'entityId': mutation['entityId'],
              'version': 5,
            },
        ],
        'latestSeq': 5,
      });
    }
    if (options.path.endsWith('/api/v1/sync/pull')) {
      return _json({
        'changes': [],
        'latestSeq': 5,
        'hasMore': false,
        'instanceId': '00000000-0000-0000-0000-00000000000a',
        'resyncRequired': false,
      });
    }
    return _json({'results': [], 'latestSeq': 0});
  }

  static ResponseBody _json(Object body) => .fromString(
    jsonEncode(body),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}
