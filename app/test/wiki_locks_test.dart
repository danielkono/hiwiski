import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/domain/access/access_rules.dart';
import 'package:hiwiski/domain/common/item_ref.dart';
import 'package:hiwiski/features/wiki/area/wiki_area_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **The wiki tree's locks say who sees a page** — and stay while the server does not
/// answer.
void main() {
  const lena = '00000000-0000-0000-0000-0000000000a1';
  const jonas = '00000000-0000-0000-0000-0000000000b1';
  const kids = '00000000-0000-0000-0000-0000000000c1';

  ShareEntry entry(ShareSubjectType type, String id, ShareSource source) =>
      .new(subjectType: type, subjectId: id, level: .write, source: source);

  ShareSheet sheet(List<ShareEntry> entries) => .new(
    itemType: 'WIKI_PAGE',
    itemId: 'page',
    mayEdit: false,
    entries: entries,
  );

  // A pinboard shared with one person showed the lock of a private page — to that
  // person too.
  test('the lock is for the owner alone', () {
    final owner = entry(.member, lena, .owner);
    expect(reachOf(sheet([owner])), equals(ShareReach.private));
    expect(
      reachOf(sheet([owner, entry(.member, jonas, .direct)])),
      equals(ShareReach.people),
    );
    expect(
      reachOf(sheet([owner, entry(.group, kids, .inherited)])),
      equals(ShareReach.group),
    );
  });

  // On a hanging connection every lock was gone for the 20 seconds until the
  // request counted as offline: a private diary looked like any other page.
  test(
    'while the server does not answer, the sheet seen last counts',
    () async {
      SharedPreferences.setMockInitialValues({});
      final db = HiwiskiDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final server = _Shares();
      final api = HiwiskiApi(
        tokens: NoTokens(),
        baseUrl: 'http://hiwiski.test',
      );
      api.dio.httpClientAdapter = server;
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          localSettingsProvider.overrideWithValue(await LocalSettings.open()),
          hiwiskiApiProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);
      final diary = await container
          .read(wikiRepositoryProvider)
          .createPage(title: 'Diary');
      // Sent: a page still waiting to be created has no sheet to ask for.
      await db.delete(db.outboxEntries).go();
      await container
          .read(accessRepositoryProvider)
          .shareSheet(ItemRef.wikiPage(diary));

      server.hang = true;
      final subscription = container.listen(
        wikiAreaViewModelProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);
      await container.read(wikiAreaViewModelProvider.future);
      await pumpEventQueue();

      expect(server.waiting, isTrue);
      final state = await container.read(wikiAreaViewModelProvider.future);
      expect(state.reach[diary], equals(ShareReach.private));
    },
  );
}

/// Answers share sheets — owner alone — until [hang], then holds them; anything else
/// is offline.
class _Shares implements HttpClientAdapter {
  bool hang = false;
  bool waiting = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    if (!path.endsWith('/shares')) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    if (hang) {
      waiting = true;
      return Completer<ResponseBody>().future;
    }
    final parts = path.split('/');
    return .fromString(
      jsonEncode({
        'itemType': parts[parts.length - 3],
        'itemId': parts[parts.length - 2],
        'entries': [
          {
            'subjectType': 'MEMBER',
            'subjectId': '00000000-0000-0000-0000-0000000000a1',
            'level': 'WRITE',
            'source': 'OWNER',
          },
        ],
        'mayEdit': true,
        'myLevel': 'WRITE',
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
