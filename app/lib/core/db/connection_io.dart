import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../common/app_names.dart';
import 'reopening_executor.dart';

const _walMode = 'PRAGMA journal_mode = WAL';
const _busyTimeout = 'PRAGMA busy_timeout = 5000';

/// On the device: a file that persists. Working on offline is the whole point of the app.
///
/// A connection that failed to open is replaced by the next query instead of failing
/// every query after it (`ReopeningExecutor`).
QueryExecutor openConnection() => ReopeningExecutor(_openFile);

QueryExecutor _openFile() => driftDatabase(
  name: AppNames.product,
  native: DriftNativeOptions(
    // The background sync opens the file from an engine of its own —
    // a connection of its own, deliberately not one shared through an isolate: the
    // isolate would die with whichever engine started it, and the other would be
    // left with a dead database. Two connections to one file need SQLite's locking:
    // WAL so reads never wait for the other's writes, and a timeout instead of an
    // immediate "database is locked" when both write. The timeout first: switching a
    // new file to WAL takes the lock as well, and before it the other connection
    // holding it answered with that error at once.
    setup: (database) {
      database.execute(_busyTimeout);
      database.execute(_walMode);
    },
  ),
);

/// A database that lives only as long as it is open — for content shown, not kept.
QueryExecutor openMemoryConnection() => NativeDatabase.memory();
