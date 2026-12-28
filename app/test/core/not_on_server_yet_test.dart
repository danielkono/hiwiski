import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/core/api/hiwiski_failure.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/sync/outbox.dart';
import 'package:hiwiski/data/history/history_repository.dart';
import 'package:hiwiski/domain/common/item_ref.dart';

/// **What the server keeps about an item is not asked for before the server has the
/// item.** A page opened the moment it was created asked for its share, its history
/// and its versions while its creation was still in the outbox: three "not found"
/// answers for every new item, each an error in the app log.
void main() {
  late HiwiskiDatabase db;
  late Outbox outbox;

  setUp(() {
    db = HiwiskiDatabase(NativeDatabase.memory());
    outbox = Outbox(db);
  });
  tearDown(() => db.close());

  test('a creation in the outbox holds the item back', () async {
    final created = await outbox.add(
      entityType: EntityTypes.wikiPage,
      entityId: 'p1',
      op: SyncOps.upsert,
    );
    await outbox.add(
      entityType: EntityTypes.wikiPage,
      entityId: 'p2',
      op: SyncOps.upsert,
      baseVersion: 3,
    );

    expect(await outbox.holdsCreation('p1'), isTrue);
    // A change to an item the server has, or no change at all, holds nothing back.
    expect(await outbox.holdsCreation('p2'), isFalse);
    expect(await outbox.holdsCreation('p3'), isFalse);

    await outbox.remove(created);
    expect(await outbox.holdsCreation('p1'), isFalse);
  });

  test('the history of an item still being created is not asked for', () async {
    await outbox.add(
      entityType: EntityTypes.wikiPage,
      entityId: 'p1',
      op: SyncOps.upsert,
    );
    final repository = HistoryRepository(_NoServer(), outbox: outbox);

    await expectLater(
      repository.of(const ItemRef.wikiPage('p1')),
      throwsA(
        isA<HiwiskiFailure>().having(
          (failure) => failure.isNotOnServerYet,
          'isNotOnServerYet',
          isTrue,
        ),
      ),
    );
  });
}

/// A server that must not be asked: any request fails the test.
class _NoServer implements HiwiskiApi {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      fail('asked the server: ${invocation.memberName}');
}
