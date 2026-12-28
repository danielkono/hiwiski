import 'dart:io';

import 'package:drift/drift.dart' show Table, TableInfo;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';

void main() {
  test('an upgrade fetches everything once', () async {
    final dir = await Directory.systemTemp.createTemp('hiwiski_schema');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/hiwiski.sqlite');

    // A device a schema behind that has already pulled up to 42.
    final old = HiwiskiDatabase(NativeDatabase(file));
    await old.setLastSeq(42);
    await old.customStatement('PRAGMA user_version = 18');
    await old.close();

    final db = HiwiskiDatabase(NativeDatabase(file));
    addTearDown(db.close);

    // The snapshot comes on the next pull; the log then goes on from 42.
    expect(await db.snapshotFrom, equals(42));
  });

  test('20 brings the pinboard tables, with every column, to a device that had '
      'none', () async {
    final dir = await Directory.systemTemp.createTemp('hiwiski_schema');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/hiwiski.sqlite');

    // A device on 19: no tables for a pinboard's elements and connections.
    final old = HiwiskiDatabase(NativeDatabase(file));
    await old.customStatement('DROP TABLE pinboard_nodes');
    await old.customStatement('DROP TABLE pinboard_edges');
    await old.customStatement('PRAGMA user_version = 19');
    await old.close();

    final db = HiwiskiDatabase(NativeDatabase(file));
    addTearDown(db.close);

    for (final TableInfo<Table, Object?> table in [
      db.pinboardNodes,
      db.pinboardEdges,
    ]) {
      final columns = await db
          .customSelect('PRAGMA table_info(${table.actualTableName})')
          .get();
      expect(
        {for (final column in columns) column.read<String>('name')},
        equals({for (final column in table.$columns) column.name}),
        reason: table.actualTableName,
      );
    }
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), equals(db.schemaVersion));
    // And the snapshot fetches what the older app skipped as a type it did not know.
    expect(await db.snapshotFrom, isNotNull);
  });

  group('21 brings the pinboard a board shows', () {
    Future<Set<String>> boardColumns(HiwiskiDatabase db) async => {
      for (final column
          in await db.customSelect('PRAGMA table_info(boards)').get())
        column.read<String>('name'),
    };

    test('to a device on 20', () async {
      final dir = await Directory.systemTemp.createTemp('hiwiski_schema');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/hiwiski.sqlite');

      final old = HiwiskiDatabase(NativeDatabase(file));
      await old.customStatement('ALTER TABLE boards DROP COLUMN pinboard_id');
      await old.customStatement('PRAGMA user_version = 20');
      await old.close();

      final db = HiwiskiDatabase(NativeDatabase(file));
      addTearDown(db.close);
      expect(await boardColumns(db), contains('pinboard_id'));
      // And the snapshot fetches what the older app dropped as a field it did not
      // know.
      expect(await db.snapshotFrom, isNotNull);
    });

    // The background sync opens the file through a connection of its own and may
    // have added the column already, or been stopped right after it.
    test('without failing where the step ran half', () async {
      final dir = await Directory.systemTemp.createTemp('hiwiski_schema');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/hiwiski.sqlite');

      final old = HiwiskiDatabase(NativeDatabase(file));
      await old.customStatement('PRAGMA user_version = 20');
      await old.close();

      final db = HiwiskiDatabase(NativeDatabase(file));
      addTearDown(db.close);
      expect(await boardColumns(db), contains('pinboard_id'));
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), equals(db.schemaVersion));
    });
  });

  group('22 brings the part of its pinboard a board opens on', () {
    Future<Set<String>> boardColumns(HiwiskiDatabase db) async => {
      for (final column
          in await db.customSelect('PRAGMA table_info(boards)').get())
        column.read<String>('name'),
    };

    test('to a device on 21', () async {
      final dir = await Directory.systemTemp.createTemp('hiwiski_schema');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/hiwiski.sqlite');

      final old = HiwiskiDatabase(NativeDatabase(file));
      await old.customStatement('ALTER TABLE boards DROP COLUMN pinboard_area');
      await old.customStatement('PRAGMA user_version = 21');
      await old.close();

      final db = HiwiskiDatabase(NativeDatabase(file));
      addTearDown(db.close);
      expect(await boardColumns(db), contains('pinboard_area'));
      // And the snapshot fetches what the older app dropped as a field it did not
      // know.
      expect(await db.snapshotFrom, isNotNull);
    });

    test('without failing where the step ran half', () async {
      final dir = await Directory.systemTemp.createTemp('hiwiski_schema');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/hiwiski.sqlite');

      final old = HiwiskiDatabase(NativeDatabase(file));
      await old.customStatement('PRAGMA user_version = 21');
      await old.close();

      final db = HiwiskiDatabase(NativeDatabase(file));
      addTearDown(db.close);
      expect(await boardColumns(db), contains('pinboard_area'));
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), equals(db.schemaVersion));
    });
  });

  group('23 brings the device a start page belongs to', () {
    Future<Set<String>> boardColumns(HiwiskiDatabase db) async => {
      for (final column
          in await db.customSelect('PRAGMA table_info(boards)').get())
        column.read<String>('name'),
    };

    test('to a device on 22', () async {
      final dir = await Directory.systemTemp.createTemp('hiwiski_schema');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/hiwiski.sqlite');

      final old = HiwiskiDatabase(NativeDatabase(file));
      await old.customStatement('ALTER TABLE boards DROP COLUMN device');
      await old.customStatement('PRAGMA user_version = 22');
      await old.close();

      final db = HiwiskiDatabase(NativeDatabase(file));
      addTearDown(db.close);
      expect(await boardColumns(db), contains('device'));
      // And the snapshot fetches what the older app dropped as a field it did not
      // know.
      expect(await db.snapshotFrom, isNotNull);
    });

    test('without failing where the step ran half', () async {
      final dir = await Directory.systemTemp.createTemp('hiwiski_schema');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/hiwiski.sqlite');

      final old = HiwiskiDatabase(NativeDatabase(file));
      await old.customStatement('PRAGMA user_version = 22');
      await old.close();

      final db = HiwiskiDatabase(NativeDatabase(file));
      addTearDown(db.close);
      expect(await boardColumns(db), contains('device'));
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), equals(db.schemaVersion));
    });
  });
  group('24 brings whether members may publish a calendar', () {
    Future<Set<String>> calendarColumns(HiwiskiDatabase db) async => {
      for (final column
          in await db.customSelect('PRAGMA table_info(calendars)').get())
        column.read<String>('name'),
    };

    test('to a device on 23', () async {
      final dir = await Directory.systemTemp.createTemp('hiwiski_schema');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/hiwiski.sqlite');

      final old = HiwiskiDatabase(NativeDatabase(file));
      await old.customStatement(
        'ALTER TABLE calendars DROP COLUMN publishable',
      );
      await old.customStatement('PRAGMA user_version = 23');
      await old.close();

      final db = HiwiskiDatabase(NativeDatabase(file));
      addTearDown(db.close);
      expect(await calendarColumns(db), contains('publishable'));
      // And the snapshot fetches what the older app dropped as a field it did not
      // know.
      expect(await db.snapshotFrom, isNotNull);
    });

    test('without failing where the step ran half', () async {
      final dir = await Directory.systemTemp.createTemp('hiwiski_schema');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/hiwiski.sqlite');

      final old = HiwiskiDatabase(NativeDatabase(file));
      await old.customStatement('PRAGMA user_version = 23');
      await old.close();

      final db = HiwiskiDatabase(NativeDatabase(file));
      addTearDown(db.close);
      expect(await calendarColumns(db), contains('publishable'));
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), equals(db.schemaVersion));
    });
  });
}
