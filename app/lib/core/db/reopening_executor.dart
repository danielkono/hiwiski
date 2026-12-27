import 'dart:async';

import 'package:drift/backends.dart';
import 'package:flutter/foundation.dart';

import '../common/app_log.dart';

/// Opens a connection to the database file.
typedef OpenExecutor = QueryExecutor Function();

/// A connection to the database that does not stay broken after a failed open.
///
/// Drift keeps the failure of opening a connection — a migration step that threw, a
/// file that could not be opened, a background isolate that could not be started —
/// and answers every later query on that connection with the same error, for as long
/// as the connection lives. One such moment at startup left every screen on "Something
/// went wrong" until the app was force-quit: the page's error, the sync banner's,
/// every area the same. A cause that passes is common here — the background sync
/// opens the same file through a connection of its own and may hold the write lock
/// while it migrates or writes.
///
/// So the connection that failed to open is dropped and the next query opens a new
/// one: the failure still reaches whoever asked, and the screens that ask again
/// (`FailedProviders`) find a database that opens. Only the opening is watched; a
/// query or a transaction that fails on an open connection is the query's own error.
class ReopeningExecutor extends QueryExecutor {
  ReopeningExecutor(this._open) : _inner = _open();

  final OpenExecutor _open;
  QueryExecutor _inner;
  bool _closed = false;

  /// How many connections were dropped after a failed open — for the tests.
  @visibleForTesting
  int reopened = 0;

  @override
  SqlDialect get dialect => _inner.dialect;

  @override
  Future<bool> ensureOpen(QueryExecutorUser user) async {
    final inner = _inner;
    try {
      return await inner.ensureOpen(user);
    } catch (error, stack) {
      // Several queries wait for the same open and fail together: only the first
      // replaces the connection, the others would throw away the new one.
      if (!_closed && identical(inner, _inner)) {
        // The same error object reaches the screens; recorded here, with where it
        // happened, they find its reference.
        AppLog.error(_notOpened, error, stack, {_reopened: reopened + 1});
        reopened++;
        _inner = _open();
        unawaited(_closeQuietly(inner));
      }
      rethrow;
    }
  }

  static const _notOpened = 'database did not open';
  static const _reopened = 'reopened';

  /// A connection that never opened may fail its close as well; it is gone either
  /// way.
  static Future<void> _closeQuietly(QueryExecutor executor) async {
    try {
      await executor.close();
    } on Object catch (error) {
      AppLog.warning('dropped database connection did not close', error);
    }
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    String statement,
    List<Object?> args,
  ) => _inner.runSelect(statement, args);

  @override
  Future<int> runInsert(String statement, List<Object?> args) =>
      _inner.runInsert(statement, args);

  @override
  Future<int> runUpdate(String statement, List<Object?> args) =>
      _inner.runUpdate(statement, args);

  @override
  Future<int> runDelete(String statement, List<Object?> args) =>
      _inner.runDelete(statement, args);

  @override
  Future<void> runCustom(String statement, [List<Object?>? args]) =>
      _inner.runCustom(statement, args);

  @override
  Future<void> runBatched(BatchedStatements statements) =>
      _inner.runBatched(statements);

  @override
  TransactionExecutor beginTransaction() => _inner.beginTransaction();

  @override
  QueryExecutor beginExclusive() => _inner.beginExclusive();

  @override
  Future<void> close() {
    _closed = true;
    return _inner.close();
  }
}
