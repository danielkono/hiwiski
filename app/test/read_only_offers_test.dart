import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/features/calendar/event_sheet/event_sheet_view_model.dart';
import 'package:hiwiski/features/calendar/manage_calendars/manage_calendars_view_model.dart';
import 'package:hiwiski/features/todo/detail/todo_detail_view_model.dart';
import 'package:hiwiski/features/wiki/recipe_shopping/recipe_shopping_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **What the member may only read offers no writing.** A new event preselected the
/// family calendar shared to read, "Manage calendars" listed it with its edit
/// button, a recipe's ingredients went onto a list to check off only, and offline a
/// task on such a list offered "Edit" — each refused afterwards.
void main() {
  late HiwiskiDatabase db;
  late ProviderContainer container;
  late _Shares shares;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = HiwiskiDatabase(NativeDatabase.memory());
    shares = _Shares();
    final api = HiwiskiApi(tokens: NoTokens(), baseUrl: 'http://hiwiski.test')
      ..dio.httpClientAdapter = shares;
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        localSettingsProvider.overrideWithValue(await LocalSettings.open()),
        hiwiskiApiProvider.overrideWithValue(api),
        deviceTimeZoneProvider.overrideWithValue('Europe/Berlin'),
        sessionFrom(signedInAnna),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<T> settled<T>(ProviderListenable<AsyncValue<T>> provider) async {
    final subscription = container.listen(provider, (_, _) {});
    addTearDown(subscription.close);
    // The share sheets come after the first state.
    for (int i = 0; i < 5; i++) {
      await pumpEventQueue();
    }
    return container.read(provider).requireValue;
  }

  Future<void> calendar(String id, String owner, {String? level}) async {
    await db
        .into(db.calendars)
        .insert(
          CalendarsCompanion.insert(
            id: id,
            ownerId: owner,
            name: Value(id),
            position: Value(id.codeUnitAt(0)),
          ),
        );
    if (level != null) shares.levels[id] = level;
  }

  Future<void> list(String id, String owner, {String? level}) async {
    await db
        .into(db.todoLists)
        .insert(
          TodoListsCompanion.insert(
            id: id,
            ownerId: owner,
            name: Value(id),
            kind: const Value(ListKinds.shopping),
          ),
        );
    if (level != null) shares.levels[id] = level;
  }

  test('a new event goes into a calendar the member may write, '
      'their own first', () async {
    await calendar('a-family', 'ben', level: 'READ');
    await calendar('b-school', 'ben', level: 'WRITE');
    await calendar('c-mine', 'anna');

    final state = await settled(eventSheetViewModelProvider);

    expect(
      state.calendars.map((calendar) => calendar.id),
      orderedEquals(['c-mine', 'b-school']),
    );
  });

  test('a calendar shared to read is listed, but not to edit', () async {
    await calendar('a-family', 'ben', level: 'READ');
    await calendar('b-school', 'ben', level: 'WRITE');
    await calendar('c-mine', 'anna');

    final state = await settled(manageCalendarsViewModelProvider);

    expect({
      for (final managed in state.calendars)
        managed.calendar.id: managed.editable,
    }, equals({'a-family': false, 'b-school': true, 'c-mine': true}));
  });

  test('ingredients go onto a list the member may add to', () async {
    await list('a-shop', 'ben', level: 'CHECK');
    await list('b-market', 'anna');

    final lists = await settled(recipeShoppingViewModelProvider);

    expect(
      lists.map((summary) => summary.list.id),
      orderedEquals(['b-market']),
    );
  });

  test("offline, a task without a sheet of its own takes its list's", () async {
    await db
        .into(db.todoLists)
        .insert(
          TodoListsCompanion.insert(
            id: 'board',
            ownerId: 'ben',
            name: const Value('Chores'),
          ),
        );
    shares.levels['board'] = 'CHECK';
    await db
        .into(db.todos)
        .insert(
          TodosCompanion.insert(
            id: 'card',
            ownerId: 'ben',
            listId: 'board',
            title: const Value('Bins'),
          ),
        );

    final state = await settled(todoDetailViewModelProvider('card'));

    expect(state?.writable, isFalse);
    expect(state?.mayCheckOff, isTrue);
  });
}

/// The share sheets of [levels]; every other request finds the server offline —
/// the task's own sheet among them.
class _Shares implements HttpClientAdapter {
  final levels = <String, String>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final parts = options.path.split('/');
    final level = parts.length > 2 ? levels[parts[parts.length - 2]] : null;
    if (!options.path.endsWith('/shares') || level == null) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    return .fromString(
      jsonEncode({
        'itemType': parts[parts.length - 3],
        'itemId': parts[parts.length - 2],
        'entries': <Object>[],
        'mayEdit': false,
        'myLevel': level,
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
