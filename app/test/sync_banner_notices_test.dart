import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/link_index.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/app/stores.dart';
import 'package:hiwiski/components/sync_banner/sync_banner_view_model.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/sync/sync_status.dart';
import 'package:hiwiski/data/app_info/app_info_repository.dart';
import 'package:hiwiski/data/sync/sync_repository.dart';
import 'package:hiwiski/domain/links/link_index.dart';
import 'package:hiwiski/domain/sync/sync_items.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **A notice above every page can be closed, and stays closed for as long as it
/// holds:** offline until the device was online again, an older server for its
/// version. That the app is too old for the server cannot be closed.
void main() {
  late LocalSettings settings;
  late HiwiskiDatabase db;
  late StreamController<SyncStatus> changes;
  late _Sync sync;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await LocalSettings.open();
    db = HiwiskiDatabase(NativeDatabase.memory());
    changes = StreamController<SyncStatus>.broadcast();
    sync = _Sync(changes.stream);
  });

  tearDown(() async {
    await changes.close();
    await db.close();
  });

  ProviderContainer device({
    String app = '2026.1.16',
    String server = '2026.1.16',
    String minimum = '2026.1.0',
  }) {
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        sessionAt(
          signedInAnna.copyWith(
            handshake: Handshake(
              apiVersion: 'v1',
              serverVersion: server,
              minClientVersion: minimum,
              setupCompleted: true,
              cleartext: false,
            ),
          ),
        ),
        syncRepositoryProvider.overrideWithValue(sync),
        databaseProvider.overrideWithValue(db),
        localSettingsProvider.overrideWithValue(settings),
        servedWebAppProvider.overrideWithValue(false),
        linkIndexProvider.overrideWithValue(LinkIndex.from(const [])),
        appInfoRepositoryProvider.overrideWithValue(_App(app)),
      ],
    );
    addTearDown(container.dispose);
    container.listen(syncBannerViewModelProvider, (_, _) {});
    return container;
  }

  Future<SyncBannerState> banner(ProviderContainer container) async {
    // The app's version comes a moment after the banner.
    await pumpEventQueue();
    return container.read(syncBannerViewModelProvider.future);
  }

  Future<void> report(SyncStatus status) async {
    sync.status = status;
    changes.add(status);
    await pumpEventQueue();
  }

  SyncBannerViewModel commands(ProviderContainer container) =>
      container.read(syncBannerViewModelProvider.notifier);

  group('offline', () {
    test('closed, it stays away while the device is offline', () async {
      final container = device();
      await report(const SyncStatus(online: false));
      expect((await banner(container)).offline, isTrue);

      await commands(container).dismissOffline();
      expect((await banner(container)).offline, isFalse);

      // Another attempt, still out of reach.
      await report(const SyncStatus(online: false, pending: 2));
      expect((await banner(container)).offline, isFalse);
    });

    test('it comes back the next time the device is offline', () async {
      final container = device();
      await report(const SyncStatus(online: false));
      await commands(container).dismissOffline();

      await report(SyncStatus(lastSyncedAt: DateTime(2026, 12, 25, 9)));
      await report(
        SyncStatus(online: false, lastSyncedAt: DateTime(2026, 12, 25, 9)),
      );
      expect((await banner(container)).offline, isTrue);
    });

    test('closed, it stays away after a restart offline', () async {
      final first = device();
      await report(const SyncStatus(online: false));
      await commands(first).dismissOffline();
      first.dispose();

      final restarted = device();
      expect((await banner(restarted)).offline, isFalse);
    });

    test('a sync before the notice was built counts too', () async {
      final first = device();
      await report(const SyncStatus(online: false));
      await commands(first).dismissOffline();
      first.dispose();

      // Started again online, and the server reached before the banner was built.
      sync.status = SyncStatus(lastSyncedAt: DateTime(2026, 12, 25, 9));
      final restarted = device();
      await report(
        SyncStatus(online: false, lastSyncedAt: DateTime(2026, 12, 25, 9)),
      );
      expect((await banner(restarted)).offline, isTrue);
    });
  });

  group('an older server', () {
    test('is named with both versions', () async {
      final state = await banner(device(server: '2026.1.15'));
      expect(state.olderServer, equals('2026.1.15'));
      expect(state.appVersion, equals('2026.1.16'));
    });

    test('closed, does not come back for that version', () async {
      final first = device(server: '2026.1.15');
      await banner(first);
      await commands(first).dismissOlderServer();
      expect((await banner(first)).olderServer, isNull);
      first.dispose();

      expect((await banner(device(server: '2026.1.15'))).olderServer, isNull);
    });

    test('a candidate of the same version is no older server', () async {
      final state = await banner(device(server: '2026.1.16-rc.5'));
      expect(state.olderServer, isNull);
    });

    test('a development build compares with nothing', () async {
      final state = await banner(device(app: '0.0.0', server: '2026.1.15'));
      expect(state.olderServer, isNull);
      expect(state.requiredApp, isNull);
    });
  });

  test(
    'an app too old for the server says so, and that cannot be closed',
    () async {
      final container = device(minimum: '2026.2.0');
      expect((await banner(container)).requiredApp, equals('2026.2.0'));
    },
  );
}

class _App extends AppInfoRepository {
  const _App(this._version);

  final String _version;

  @override
  Future<({String version, String build})> version() async =>
      (version: _version, build: '1');
}

class _Sync implements SyncRepository {
  _Sync(this.statusChanges);

  @override
  final Stream<SyncStatus> statusChanges;

  @override
  SyncStatus status = const SyncStatus();

  @override
  Stream<List<SyncConflict>> watchConflicts() => .value(const []);

  @override
  Stream<List<OutboxChange>> watchStuck() => .value(const []);

  @override
  Stream<List<LeftBehindItem>> watchLeftBehind() => .value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
