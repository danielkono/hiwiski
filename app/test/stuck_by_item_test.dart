import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/db/tables.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/domain/sync/sync_items.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **A refused item is listed and counted once.** Added, ticked and unticked
/// offline, a task was refused three times, and the list showed it three times
/// under the same name: "5 changes" for three things.
void main() {
  OutboxChange change(
    String mutation,
    String item,
    Map<String, Object?> fields, {
    String? label,
    String? error,
    int second = 0,
  }) => .new(
    mutationId: mutation,
    entityType: EntityTypes.todo,
    entityId: item,
    op: SyncOps.upsert,
    fields: jsonEncode(fields),
    state: OutboxStates.rejected,
    errorCode: error,
    attempts: 1,
    createdAt: DateTime(2026, 12, 27, 21, 10, second),
    label: label,
  );

  test('one entry per item, with what all its changes carried', () {
    final shown = stuckByItem([
      change('m1', 'nail', {
        WireFields.title: 'Nail polish',
      }, label: 'Nail polish'),
      change('m2', 'popcorn', {WireFields.title: 'Popcorn'}, label: 'Popcorn'),
      change(
        'm3',
        'nail',
        {WireFields.status: TodoStatuses.done},
        error: 'access.denied',
        second: 1,
      ),
      change(
        'm4',
        'nail',
        {WireFields.status: TodoStatuses.open},
        error: 'access.denied',
        second: 2,
      ),
    ]);

    expect([
      for (final entry in shown) entry.label,
    ], equals(['Nail polish', 'Popcorn']));
    final nail = shown.first;
    expect(nail.errorCode, equals('access.denied'));
    expect(
      decodeChangeFields(nail.fields),
      equals({
        WireFields.title: 'Nail polish',
        WireFields.status: TodoStatuses.open,
      }),
    );
    expect(nail.createdAt, equals(DateTime(2026, 12, 27, 21, 10)));
  });

  test('the banner counts items, not changes', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = await LocalSettings.open();
    final db = HiwiskiDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        localSettingsProvider.overrideWithValue(settings),
        sessionFrom(signedInAnna),
      ],
    );
    addTearDown(container.dispose);
    for (final (index, item) in ['nail', 'nail', 'nail', 'popcorn'].indexed) {
      await db
          .into(db.outboxEntries)
          .insert(
            OutboxEntriesCompanion.insert(
              mutationId: 'm$index',
              entityType: EntityTypes.todo,
              entityId: item,
              op: SyncOps.upsert,
              fields: const Value('{}'),
              state: const Value(OutboxStates.rejected),
              createdAt: DateTime(2026, 12, 27, 21, 10, index),
            ),
          );
    }

    final engine = container.read(syncEngineProvider);
    await engine.refreshCounts();

    expect(engine.state.stuck, equals(2));
  });
}
