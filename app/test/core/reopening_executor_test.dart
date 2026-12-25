import 'dart:io';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/db/reopening_executor.dart';

/// **A database that failed to open once is not broken for the rest of the run.**
///
/// Drift keeps a failed open and answers every later query with it: the app stood on
/// "Something went wrong" on every screen until it was force-quit.
void main() {
  late Directory dir;
  late File file;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('hiwiski_reopen');
    file = File('${dir.path}/hiwiski.sqlite');
  });

  tearDown(() => dir.delete(recursive: true));

  /// A connection on which every write fails — the migration with it, like one
  /// that found the file locked by the background sync.
  QueryExecutor readOnly() => NativeDatabase(
    file,
    setup: (database) => database.execute('PRAGMA query_only = ON'),
  );

  test('without it, a failed open fails every later query as well', () async {
    final db = HiwiskiDatabase(readOnly());
    addTearDown(db.close);

    await expectLater(db.lastSeq, throwsA(anything));
    // The cause is long gone by now — the file can be written — and still.
    await expectLater(db.lastSeq, throwsA(anything));
  });

  test('the next query after a failed open opens a new connection', () async {
    int opened = 0;
    final executor = ReopeningExecutor(
      () => opened++ == 0 ? readOnly() : NativeDatabase(file),
    );
    final db = HiwiskiDatabase(executor);
    addTearDown(db.close);

    // Whoever asked first still learns that it failed …
    await expectLater(db.lastSeq, throwsA(anything));
    expect(executor.reopened, equals(1));

    // … and whoever asks again gets a migrated, working database.
    await db.setLastSeq(7);
    expect(await db.lastSeq, equals(7));
    expect(executor.reopened, equals(1));
  });

  test(
    'queries failing together open one new connection, not one each',
    () async {
      int opened = 0;
      final executor = ReopeningExecutor(
        () => opened++ == 0 ? readOnly() : NativeDatabase(file),
      );
      final db = HiwiskiDatabase(executor);
      addTearDown(db.close);

      final results = await Future.wait([
        for (int i = 0; i < 5; i++)
          db.lastSeq.then<Object?>((value) => value, onError: (Object e) => e),
      ]);
      expect(results, everyElement(isNot(isA<int>())));
      expect(executor.reopened, equals(1));
      expect(await db.lastSeq, equals(0));
    },
  );

  test('a database closed on purpose is not opened again', () async {
    int opened = 0;
    final executor = ReopeningExecutor(() {
      opened++;
      return NativeDatabase(file);
    });
    final db = HiwiskiDatabase(executor);
    expect(await db.lastSeq, equals(0));
    await db.close();

    await expectLater(db.lastSeq, throwsA(anything));
    expect(opened, equals(1));
    expect(executor.reopened, equals(0));
  });
}
