import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart';

import '../common/ids.dart' as ids;
import '../db/hiwiski_database.dart';
import '../common/sync_limits.dart';
import '../common/wire.dart';
import '../db/tables.dart';

/// The local queue.
///
/// Every mutation carries a client-generated `mutationId` as an idempotency key —
/// otherwise retries after a dropped connection create things twice.
/// What a change waiting in the outbox is for.
typedef OutboxTarget = ({
  String entityType,
  String entityId,
  String? containerType,
  String? containerId,
});

class Outbox {
  Outbox(this._db);

  final HiwiskiDatabase _db;

  /// The entries that wait for the user: they no longer go out on their own.
  static const _stuck = [OutboxStates.rejected, OutboxStates.blocked];

  static const _countAttempt =
      'UPDATE outbox_entries SET attempts = attempts + 1 WHERE mutation_id = ?';

  /// A new id — see [ids.newId] — and always after every one handed out before.
  ///
  /// A UUIDv7 is ordered to the millisecond only; within one, its random rest
  /// decided the order the entries went out in. An element "Undo" brought back
  /// together with its connection could go out after the connection, and the server
  /// refused the connection as pointing at nothing.
  static String newId() {
    final fresh = ids.newId();
    final last = _last;
    final id = last == null || fresh.compareTo(last) > 0 ? fresh : _after(last);
    _last = id;
    return id;
  }

  static String? _last;

  /// The id just after [id]: its random rest — the 60 bits after the version and
  /// the variant — one up. Version and variant stay what they are.
  static String _after(String id) {
    final groups = id.split(_dash);
    final variant = groups[3].substring(0, 1);
    final rest =
        BigInt.parse('${groups[3].substring(1)}${groups[4]}', radix: 16) + .one;
    // Beyond 60 bits only after 2^60 ids within one millisecond.
    if (rest.bitLength > _restBits) return ids.newId();
    final hex = rest.toRadixString(16).padLeft(_restDigits, '0');
    return [
      ...groups.take(3),
      '$variant${hex.substring(0, 3)}',
      hex.substring(3),
    ].join(_dash);
  }

  static const _dash = '-';
  static const _restBits = 60;
  static const _restDigits = 15;

  /// Stores a mutation.
  ///
  /// [dependsOn] is the `mutationId` that has to go through first — the list created
  /// offline under the task created offline. If it fails permanently, the dependent
  /// ones must not run.
  Future<String> add({
    required String entityType,
    required String entityId,
    required String op,
    Map<String, dynamic> fields = const {},
    String? containerType,
    String? containerId,
    int? baseVersion,
    String? dependsOn,
    String? label,
  }) async {
    final mutationId = newId();
    await _db
        .into(_db.outboxEntries)
        .insert(
          OutboxRow(
            mutationId: mutationId,
            entityType: entityType,
            entityId: entityId,
            containerType: containerType,
            containerId: containerId,
            op: op,
            fields: jsonEncode(fields),
            baseVersion: baseVersion,
            dependsOn: dependsOn,
            state: OutboxStates.pending,
            attempts: 0,
            createdAt: clock.now(),
            label: label,
          ),
        );
    return mutationId;
  }

  /// What goes out next — in the order it was created.
  ///
  /// Blocked and rejected entries stay put: they appear in the visible list until the
  /// user decides.
  Future<List<OutboxRow>> pending({int limit = 50}) {
    return (_db.select(_db.outboxEntries)
          ..where((entry) => entry.state.equals(OutboxStates.pending))
          // `createdAt` holds whole seconds: within one, the id decides — a UUIDv7,
          // ordered to the millisecond. Ties were left to SQLite, which keeps insert
          // order in practice but does not promise it.
          ..orderBy([
            (entry) => OrderingTerm.asc(entry.createdAt),
            (entry) => OrderingTerm.asc(entry.mutationId),
          ])
          ..limit(limit))
        .get();
  }

  /// The items and containers changes still wait for. A home screen widget keeps the
  /// device's own picture of a list while one of these is for it: the server's answer
  /// would not have the change yet.
  Future<List<OutboxTarget>> pendingTargets() async => [
    for (final row in await (_db.select(
      _db.outboxEntries,
    )..where((entry) => entry.state.equals(OutboxStates.pending))).get())
      (
        entityType: row.entityType,
        entityId: row.entityId,
        containerType: row.containerType,
        containerId: row.containerId,
      ),
  ];

  /// Whether a run could still get anything out: an entry waiting, or one parked
  /// until the next pull brings its board.
  Future<bool> holdsOutgoing() async {
    final entry =
        await (_db.select(_db.outboxEntries)
              ..where(
                (entry) => entry.state.isIn(const [
                  OutboxStates.pending,
                  OutboxStates.parked,
                ]),
              )
              ..limit(1))
            .getSingleOrNull();
    return entry != null;
  }

  Stream<int> watchPendingCount() {
    final query = _db.selectOnly(_db.outboxEntries)
      ..addColumns([_db.outboxEntries.mutationId.count()])
      ..where(_db.outboxEntries.state.equals(OutboxStates.pending));
    return query
        .map((row) => row.read(_db.outboxEntries.mutationId.count()) ?? 0)
        .watchSingle();
  }

  /// Everything that is stuck — for the visible list.
  ///
  /// "Plan vacation and 3 more changes could not be applied."
  /// [Try again] [View] [Discard]
  Stream<List<OutboxRow>> watchStuck() {
    return (_db.select(_db.outboxEntries)
          ..where((entry) => entry.state.isIn(_stuck))
          ..orderBy([
            (entry) => OrderingTerm.asc(entry.createdAt),
            (entry) => OrderingTerm.asc(entry.mutationId),
          ]))
        .watch();
  }

  Future<void> remove(String mutationId) => (_db.delete(
    _db.outboxEntries,
  )..where((entry) => entry.mutationId.equals(mutationId))).go();

  /// A `rejected` blocks the whole chain and appears to the user **as a group**.
  Future<void> reject(String mutationId, String? code) async {
    await _db.transaction(() async {
      await (_db.update(
        _db.outboxEntries,
      )..where((entry) => entry.mutationId.equals(mutationId))).write(
        OutboxEntriesCompanion(
          state: const Value(OutboxStates.rejected),
          errorCode: Value(code),
        ),
      );
      await _blockDependents(mutationId);
    });
  }

  Future<void> _blockDependents(String mutationId) async {
    final dependents = await (_db.select(
      _db.outboxEntries,
    )..where((entry) => entry.dependsOn.equals(mutationId))).get();
    for (final dependent in dependents) {
      await (_db.update(
        _db.outboxEntries,
      )..where((entry) => entry.mutationId.equals(dependent.mutationId))).write(
        const OutboxEntriesCompanion(state: Value(OutboxStates.blocked)),
      );
      await _blockDependents(dependent.mutationId);
    }
  }

  // --- Held: a value beyond the server's limit --------------------------------------

  /// Holds [mutationId] back: a value in it is beyond the server's limit
  /// ([SyncLimits]). It shows with the changes that cannot be synced, under
  /// `sync.value_too_large`, and what depends on it waits — the same as a rejection,
  /// only decided on the device, so the change itself stays where it was written.
  Future<void> hold(String mutationId) =>
      reject(mutationId, SyncLimits.valueTooLarge);

  /// [mutationId] waits for an entry that cannot go out yet.
  Future<void> block(String mutationId) =>
      (_db.update(
        _db.outboxEntries,
      )..where((entry) => entry.mutationId.equals(mutationId))).write(
        const OutboxEntriesCompanion(state: Value(OutboxStates.blocked)),
      );

  bool _isHeld(OutboxRow entry) =>
      entry.state == OutboxStates.rejected &&
      entry.errorCode == SyncLimits.valueTooLarge;

  /// A new change of [entityId] takes over [fields] from the held entries of the
  /// item, or all of them for a delete ([everything]): the newer value is the one
  /// that counts. A held entry left with nothing goes; one whose remaining values fit
  /// again goes out after all. Either way, what waited for it waits no longer.
  ///
  /// So shortening a page that was too long syncs it — the held entry does not stay
  /// behind with the old, longer text.
  Future<void> supersedeHeld(
    String entityId,
    Iterable<String> fields, {
    bool everything = false,
  }) async {
    final held = await (_db.select(
      _db.outboxEntries,
    )..where((entry) => entry.entityId.equals(entityId))).get();
    final taken = fields.toSet();
    for (final entry in held.where(_isHeld)) {
      final remaining = everything
          ? const <String, dynamic>{}
          : {
              for (final MapEntry(:key, :value)
                  in (jsonDecode(entry.fields) as Map<String, dynamic>).entries)
                if (!taken.contains(key)) key: value,
            };
      if (remaining.isEmpty && entry.op != SyncOps.delete) {
        await _drop(entry);
      } else if (SyncLimits.exceeded(remaining) == null) {
        await (_db.update(
          _db.outboxEntries,
        )..where((row) => row.mutationId.equals(entry.mutationId))).write(
          OutboxEntriesCompanion(
            fields: Value(jsonEncode(remaining)),
            state: const Value(OutboxStates.pending),
            errorCode: const Value(null),
          ),
        );
        await _release(entry.mutationId);
      } else {
        await (_db.update(
          _db.outboxEntries,
        )..where((row) => row.mutationId.equals(entry.mutationId))).write(
          OutboxEntriesCompanion(fields: Value(jsonEncode(remaining))),
        );
      }
    }
  }

  /// Whether a new entry hanging off [dependsOn] has to wait: its prerequisite is
  /// a new item held back or refused — the server does not know the item yet, and
  /// would refuse what needs it as well — or waits itself.
  Future<bool> waitsOn(String? dependsOn) async {
    if (dependsOn == null) return false;
    final parent = await (_db.select(
      _db.outboxEntries,
    )..where((entry) => entry.mutationId.equals(dependsOn))).getSingleOrNull();
    if (parent == null) return false;
    return parent.state == OutboxStates.blocked ||
        (parent.state == OutboxStates.rejected &&
            parent.op == SyncOps.upsert &&
            parent.baseVersion == null);
  }

  /// Removes a held entry; what depended on it now depends on what it depended on,
  /// and goes out again unless that one is stuck as well.
  Future<void> _drop(OutboxRow entry) async {
    final dependents = await (_db.select(
      _db.outboxEntries,
    )..where((row) => row.dependsOn.equals(entry.mutationId))).get();
    await (_db.update(_db.outboxEntries)
          ..where((row) => row.dependsOn.equals(entry.mutationId)))
        .write(OutboxEntriesCompanion(dependsOn: Value(entry.dependsOn)));
    await remove(entry.mutationId);
    final dependsOn = entry.dependsOn;
    final parent = dependsOn == null
        ? null
        : await (_db.select(_db.outboxEntries)
                ..where((row) => row.mutationId.equals(dependsOn)))
              .getSingleOrNull();
    if (parent != null && _stuck.contains(parent.state)) return;
    for (final dependent in dependents) {
      if (dependent.state != OutboxStates.blocked) continue;
      await _unblock(dependent.mutationId);
    }
  }

  /// The blocked entries below [mutationId] go out again.
  Future<void> _release(String mutationId) async {
    final dependents =
        await (_db.select(_db.outboxEntries)..where(
              (entry) =>
                  entry.dependsOn.equals(mutationId) &
                  entry.state.equals(OutboxStates.blocked),
            ))
            .get();
    for (final dependent in dependents) {
      await _unblock(dependent.mutationId);
    }
  }

  Future<void> _unblock(String mutationId) async {
    await (_db.update(
      _db.outboxEntries,
    )..where((row) => row.mutationId.equals(mutationId))).write(
      const OutboxEntriesCompanion(state: Value(OutboxStates.pending)),
    );
    await _release(mutationId);
  }

  /// Temporary errors keep running with backoff and show nothing — an unreachable
  /// server is not an error on the go but everyday life.
  Future<void> countAttempt(String mutationId) async {
    await _db.customStatement(_countAttempt, [mutationId]);
  }

  /// "Try again" on the visible list.
  ///
  /// An entry the server refused goes out under a new mutation id. The server keeps
  /// the answer to every mutation id and gives a resent one the same answer, a
  /// refusal included — so under its old id a change refused while its list was
  /// archived stayed refused after the list was back, and "Try again" could never
  /// succeed. The new id keeps the entry's place in the queue, which `createdAt`
  /// decides first, and what waited for it now waits for the new id.
  ///
  /// An entry held on the device ([hold]) never reached the server and keeps its id.
  Future<void> retryAll() => _db.transaction(() async {
    final stuck =
        await (_db.select(_db.outboxEntries)
              ..where((entry) => entry.state.isIn(_stuck))
              ..orderBy([
                (entry) => OrderingTerm.asc(entry.createdAt),
                (entry) => OrderingTerm.asc(entry.mutationId),
              ]))
            .get();
    for (final entry in stuck) {
      final refused = entry.state == OutboxStates.rejected && !_isHeld(entry);
      final mutationId = refused ? newId() : entry.mutationId;
      await (_db.update(
        _db.outboxEntries,
      )..where((row) => row.mutationId.equals(entry.mutationId))).write(
        OutboxEntriesCompanion(
          mutationId: Value(mutationId),
          state: const Value(OutboxStates.pending),
          errorCode: const Value(null),
          attempts: const Value(0),
        ),
      );
      if (refused) {
        await (_db.update(_db.outboxEntries)
              ..where((row) => row.dependsOn.equals(entry.mutationId)))
            .write(OutboxEntriesCompanion(dependsOn: Value(mutationId)));
      }
    }
  });

  /// "Discard" — the user has seen the list and decided. Returns what was given up,
  /// for the sync to take it back on the device as well (`SyncEngine.discardStuck`).
  Future<List<OutboxRow>> discardStuck() => _db.transaction(() async {
    final stuck = await (_db.select(
      _db.outboxEntries,
    )..where((entry) => entry.state.isIn(_stuck))).get();
    await (_db.delete(
      _db.outboxEntries,
    )..where((entry) => entry.state.isIn(_stuck))).go();
    return stuck;
  });

  /// Whether [entityId] is still being created: its first change, the one without a
  /// base version, has not gone through. Until it has, the server knows nothing of
  /// the item.
  Future<bool> holdsCreation(String entityId) async {
    final row =
        await (_db.select(_db.outboxEntries)
              ..where(
                (entry) =>
                    entry.entityId.equals(entityId) &
                    entry.op.equals(SyncOps.upsert) &
                    entry.baseVersion.isNull(),
              )
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }

  /// The last still-open mutation for this item — the new one hangs off it.
  Future<String?> lastPendingFor(String entityId) async {
    final row =
        await (_db.select(_db.outboxEntries)
              ..where((entry) => entry.entityId.equals(entityId))
              ..orderBy([
                (entry) => OrderingTerm.desc(entry.createdAt),
                (entry) => OrderingTerm.desc(entry.mutationId),
              ])
              ..limit(1))
            .getSingleOrNull();
    return row?.mutationId;
  }
}
