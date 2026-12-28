import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/core/common/ids.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/data/todo/todo_repository.dart';
import 'package:hiwiski/domain/todo/series.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// **Ticking off a recurring task records the occurrence and moves the task on**:
/// before, the whole task was set done and the series ended with its first tick.
void main() {
  late HiwiskiDatabase db;
  late ProviderContainer container;
  late TodoRepository todos;
  late String listId;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = HiwiskiDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        localSettingsProvider.overrideWithValue(await LocalSettings.open()),
      ],
    );
    todos = container.read(todoRepositoryProvider);
    listId = await todos.createList(name: 'Home', kind: ListKinds.standard);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> tickFirst() async {
    final todo = (await todos.watchTodos(listId).first).single;
    await todos.setStatus(todo, true);
  }

  test('a weekly task stays open and is due a week later', () async {
    await todos.createTodo(
      listId: listId,
      title: 'Bins',
      dueDate: DateTime(2026, 12, 28),
      rrule: 'FREQ=WEEKLY;BYDAY=MO',
    );

    await tickFirst();

    final todo = (await todos.watchTodos(listId).first).single;
    expect(todo.status, equals(TodoStatuses.open));
    expect(todo.due, equals(DateTime(2027, 1, 4)));
    // The series still starts where it did; only the occurrence goes out.
    expect(todo.dueDate, equals(DateTime(2026, 12, 28)));
    final sent = (await db.select(db.outboxEntries).get()).last;
    expect(sent.entityType, equals(EntityTypes.todoOccurrence));
    expect(sent.containerId, equals(todo.id));
    expect(
      jsonDecode(sent.fields),
      equals({
        WireFields.occurrenceDate: '2026-12-28',
        WireFields.skipped: false,
      }),
    );
    expect(
      sent.entityId,
      equals(occurrenceId(todo.id, DateTime(2026, 12, 28))),
    );
  });

  test('ticked again, it moves on another week', () async {
    await todos.createTodo(
      listId: listId,
      title: 'Bins',
      dueDate: DateTime(2026, 12, 28),
      rrule: 'FREQ=WEEKLY;BYDAY=MO',
    );

    await tickFirst();
    await tickFirst();

    expect(
      (await todos.watchTodos(listId).first).single.due,
      equals(DateTime(2027, 1, 11)),
    );
  });

  test('the last occurrence of a series ends it', () async {
    await todos.createTodo(
      listId: listId,
      title: 'Vaccination',
      dueDate: DateTime(2026, 12, 28),
      rrule: 'FREQ=WEEKLY;COUNT=2',
    );

    await tickFirst();
    expect(
      (await todos.watchTodos(listId).first).single.status,
      equals(TodoStatuses.open),
    );
    await tickFirst();

    expect(
      (await todos.watchTodos(listId).first).single.status,
      equals(TodoStatuses.done),
    );
  });

  test('a task without a rule is set done as before', () async {
    await todos.createTodo(
      listId: listId,
      title: 'Once',
      dueDate: DateTime(2026, 12, 28),
    );

    await tickFirst();

    expect(
      (await todos.watchTodos(listId).first).single.status,
      equals(TodoStatuses.done),
    );
  });

  test('the same day ticked off on two devices is one occurrence', () {
    expect(
      occurrenceId('todo', DateTime(2026, 12, 28)),
      equals(occurrenceId('todo', DateTime(2026, 12, 28, 23, 59))),
    );
    expect(
      occurrenceId('todo', DateTime(2026, 12, 28)),
      isNot(equals(occurrenceId('todo', DateTime(2027, 1, 4)))),
    );
  });

  test('the first open occurrence skips the settled days', () {
    expect(
      Series.firstOpen(
        rrule: 'FREQ=DAILY',
        start: DateTime(2026, 12, 28),
        settled: {DateTime(2026, 12, 28), DateTime(2026, 12, 30)},
      ),
      equals(DateTime(2026, 12, 29)),
    );
  });
}
