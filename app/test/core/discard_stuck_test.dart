import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// **"Discard all" gives a refused change up on the device too.** It only took the
/// entries out of the outbox: a list an older server refused stayed on the phone,
/// after the app had said it was gone.
void main() {
  late HiwiskiDatabase db;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final settings = await LocalSettings.open();
    db = HiwiskiDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        localSettingsProvider.overrideWithValue(settings),
      ],
    );
  });

  tearDown(() {
    container.dispose();
    return db.close();
  });

  Future<void> refuseAll(String code) async {
    for (final entry in await db.select(db.outboxEntries).get()) {
      await container
          .read(syncEngineProvider)
          .applyResult(
            MutationResult(
              mutationId: entry.mutationId,
              status: .rejected,
              entityId: entry.entityId,
              code: code,
            ),
          );
    }
  }

  test(
    'a new item the server refused is removed, and what waited for it',
    () async {
      final todos = container.read(todoRepositoryProvider);
      final listId = await todos.createList(
        name: 'Raclette',
        kind: ListKinds.standard,
      );
      await todos.createTodo(listId: listId, title: 'Cheese');
      await refuseAll('sync.unknown_entity_type');
      expect(await db.select(db.todoLists).get(), hasLength(1));

      await container.read(syncRepositoryProvider).discardStuck();

      expect(await db.select(db.outboxEntries).get(), isEmpty);
      expect(await db.select(db.todoLists).get(), isEmpty);
      expect(await db.select(db.todos).get(), isEmpty);
    },
  );

  test('a refused change is undone by the server state', () async {
    await db
        .into(db.todoLists)
        .insert(
          TodoListsCompanion.insert(
            id: 'list',
            ownerId: 'anna',
            version: const Value(3),
            name: const Value('Groceries'),
          ),
        );
    final todos = container.read(todoRepositoryProvider);
    await todos.createTodo(listId: 'list', title: 'Milk');
    final created = (await db.select(db.outboxEntries).get()).single;
    await container
        .read(syncEngineProvider)
        .applyResult(
          MutationResult(
            mutationId: created.mutationId,
            status: .applied,
            entityId: created.entityId,
            version: 4,
          ),
        );
    final milk = (await todos.watchTodos('list').first).single;
    await todos.setStatus(milk, true);
    await refuseAll('sync.constraint_violated');
    expect(await db.snapshotFrom, isNull);

    await container.read(syncRepositoryProvider).discardStuck();

    // The next pull writes the server's state over the item.
    expect(await db.snapshotFrom, isNotNull);
    expect(await db.select(db.todos).get(), hasLength(1));
  });
}
