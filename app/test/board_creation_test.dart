import 'package:drift/native.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/domain/board/board_items.dart';
import 'package:hiwiski/app/stores.dart';
import 'package:hiwiski/core/sync/sync_status.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hiwiski/features/board/start/start_view_model.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/data/board/board_repository.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;

/// **Exactly one start board and exactly one dashboard per member**.
///
/// When testing the fresh instance, the app created **two** start boards: the provider
/// above it reruns as soon as the stream of existing boards emits for the first time —
/// and at that point the first call had not finished yet. Both saw no board and created
/// one. The server rejected the second one (`board_one_per_kind`), the mutation got
/// stuck in the outbox, and the user saw "Change could not be applied" on the **next
/// task** they created — in a place, that is, that had nothing to do with the cause.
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

  test('two concurrent calls create one board, not two', () async {
    final repository = container.read(boardRepositoryProvider);

    // Exactly the race: two calls before the first one has written.
    final results = await Future.wait([
      repository.ensure('START'),
      repository.ensure('START'),
    ]);

    expect(results.first.id, equals(results.last.id));
    expect(await db.select(db.boards).get(), hasLength(1));
    // And exactly one mutation in the outbox — not two, one of which is rejected
    // forever.
    expect(await db.select(db.outboxEntries).get(), hasLength(1));
  });

  test('a second call afterwards finds the same board', () async {
    final repository = container.read(boardRepositoryProvider);

    final first = await repository.ensure('START');
    final second = await repository.ensure('START');

    expect(second.id, equals(first.id));
    expect(await db.select(db.boards).get(), hasLength(1));
  });

  test('start and dashboard are two different boards', () async {
    final repository = container.read(boardRepositoryProvider);

    final start = await repository.ensure('START');
    final dashboard = await repository.ensure('DASHBOARD');

    expect(start.id, isNot(dashboard.id));
    expect(start.layout, equals('FLOW'));
    expect(dashboard.layout, equals('GRID'));
    // Only the dashboard gets an address.
    expect(start.token, isNull);
    expect(dashboard.token, isNotNull);
  });

  group('a start page for each device', () {
    BoardRepository on(String device) => .new(
      db: db,
      writes: container.read(localWritesProvider),
      currentMemberId: () => 'anna',
      device: () async => device,
    );

    test(
      'a new device starts from the start page of before, tiles and all',
      () async {
        final before = on('old app');
        await before.addWidget(
          board: await before.ensure(BoardKinds.start),
          kind: 'CALENDAR',
          existing: const [],
        );
        final legacy = (await before.watchBoards().first).single;
        await before.setPinboard(legacy, 'p1');

        final phone = await on('phone').ensureStart();

        expect(phone.kind, equals(BoardKinds.deviceStart));
        expect(phone.device, equals('phone'));
        expect(phone.pinboardId, equals('p1'));
        final tiles = await on('phone').watchWidgets(phone.id).first;
        expect(tiles.map((tile) => tile.kind), equals(['CALENDAR']));
        // Tiles of its own, not the ones of before moved over.
        final old = await on('phone').watchWidgets(legacy.id).first;
        expect(tiles.single.id, isNot(old.single.id));
        // On the server too: the page with its device, the tile after it.
        final made = await (db.select(
          db.outboxEntries,
        )..where((row) => row.entityId.equals(phone.id))).getSingle();
        expect(made.fields, contains('"device":"phone"'));
        final tile = await (db.select(
          db.outboxEntries,
        )..where((row) => row.entityId.equals(tiles.single.id))).getSingle();
        expect(tile.containerId, equals(phone.id));
      },
    );

    test('each device keeps its own', () async {
      final phone = await on('phone').ensureStart();
      final tablet = await on('tablet').ensureStart();
      expect(tablet.id, isNot(phone.id));
      // Asked again, each finds its own.
      expect((await on('phone').ensureStart()).id, equals(phone.id));

      await on('tablet').setPinboard(tablet, 'p2');
      final boards = await on('phone').watchBoards().first;
      expect(
        (await on('phone').startOf(boards, answered: true))!.pinboardId,
        isNull,
      );
      expect(
        (await on('tablet').startOf(boards, answered: true))!.pinboardId,
        equals('p2'),
      );
    });

    test('a server that keeps one start page per member gets none of a device: '
        'the device shows the one of before', () async {
      final before = await on('old app').ensure(BoardKinds.start);
      final boards = await on('phone').watchBoards().first;
      final sent = (await db.select(db.outboxEntries).get()).length;

      final shown = await on('phone')
          .startOf(boards, answered: true, perDevice: false);

      expect(shown?.id, equals(before.id));
      expect(await db.select(db.outboxEntries).get(), hasLength(sent));
    });

    test('which server keeps a start page for each device', () {
      expect(startPagePerDevice('2026.1.15'), isFalse);
      expect(startPagePerDevice('2026.1.16-rc.5'), isTrue);
      expect(startPagePerDevice('2026.2.0'), isTrue);
      // Unknown: a development build, or no handshake yet.
      expect(startPagePerDevice('dev'), isTrue);
      expect(startPagePerDevice(null), isTrue);
    });

    test('a new device copies the start page changed last', () async {
      // As the server numbered the changes: the tablet's tile changed after the
      // start page of before, although the tablet's page itself did not.
      for (final (id, kind, device, version) in [
        ('before', BoardKinds.start, null, 5),
        ('tablet', BoardKinds.deviceStart, 'tablet', 3),
      ]) {
        await db
            .into(db.boards)
            .insert(
              BoardsCompanion.insert(
                id: id,
                ownerId: 'anna',
                kind: Value(kind),
                device: Value(device),
                version: Value(version),
              ),
            );
      }
      for (final (id, board, kind, version) in [
        ('t1', 'before', 'CALENDAR', 5),
        ('t2', 'tablet', 'TODO_LISTS', 9),
      ]) {
        await db
            .into(db.widgets)
            .insert(
              WidgetsCompanion.insert(
                id: id,
                ownerId: 'anna',
                boardId: board,
                kind: kind,
                version: Value(version),
              ),
            );
      }

      final phone = await on('phone').ensureStart();

      final tiles = await on('phone').watchWidgets(phone.id).first;
      expect(tiles.map((tile) => tile.kind), equals(['TODO_LISTS']));
    });
  });

  group('new device', () {
    // The phone opening the page for the first time: empty database, not synced yet.
    // A board created here collides with the one the computer already has.
    Future<ProviderContainer> newDevice(
      SyncStatus status, {
      int lastSeq = 0,
    }) async {
      final settings = await LocalSettings.open();
      await db.setLastSeq(lastSeq);
      final device = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          localSettingsProvider.overrideWithValue(settings),
          syncStatusProvider.overrideWithValue(status),
        ],
      );
      addTearDown(device.dispose);
      return device;
    }

    // Without a listener Riverpod pauses the provider — and `.future` would never return.
    Future<Board> start(ProviderContainer device) async {
      final sub = device.listen(startViewModelProvider, (_, _) {});
      addTearDown(sub.close);
      return (await device.read(startViewModelProvider.future)).board;
    }

    test('creates no board before the first sync', () async {
      final device = await newDevice(const SyncStatus());
      final board = start(device);
      // Every pending step runs to its end — the existing boards delivered, and still
      // no board. Not a fixed pause, which a board created slowly would have passed.
      await pumpEventQueue(times: 200);

      expect(device.read(startViewModelProvider).isLoading, isTrue);
      // Left open on purpose: the test is about what happens meanwhile.
      board.ignore();
      expect(await db.select(db.boards).get(), isEmpty);
      expect(await db.select(db.outboxEntries).get(), isEmpty);
    });

    test('creates one if a pull has happened before', () async {
      final device = await newDevice(const SyncStatus(), lastSeq: 7);

      final board = await start(device);

      expect(board.kind, equals('DEVICE_START'));
      expect(await db.select(db.boards).get(), hasLength(1));
    });

    test('creates one once the sync in this session has finished', () async {
      final device = await newDevice(SyncStatus(lastSyncedAt: DateTime(2026)));

      final board = await start(device);

      expect(board.kind, equals('DEVICE_START'));
    });

    // The first sync reached the server and failed: waiting for a pull that does not
    // come kept the start screen loading for good.
    test('creates one when the first sync failed', () async {
      final device = await newDevice(const SyncStatus(lastAttemptFailed: true));

      final board = await start(device);

      expect(board.kind, equals('DEVICE_START'));
    });

    test('creates one offline anyway', () async {
      final device = await newDevice(const SyncStatus(online: false));

      final board = await start(device);

      expect(board.kind, equals('DEVICE_START'));
    });
  });
}
