import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/app/stores.dart';
import 'package:hiwiski/core/sync/sync_status.dart';
import 'package:hiwiski/data/access/access_repository.dart';
import 'package:hiwiski/data/media/media_repository.dart';
import 'package:hiwiski/data/sync/sync_repository.dart';

import 'support/fakes.dart';

/// A picture another device uploads once this one has given up asking for it tells
/// this device nothing: the next sync here asks again for the pictures that gave up,
/// and keeps the thumbnails of the images new since the last. A share of the member
/// changed elsewhere has the share sheets shown asked again.
void main() {
  test('a finished sync asks again for the pictures that gave up', () async {
    final changes = StreamController<SyncStatus>.broadcast();
    addTearDown(changes.close);
    final media = _Media();
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        sessionAt(signedInAnna),
        syncRepositoryProvider.overrideWithValue(_Sync(changes.stream)),
        mediaRepositoryProvider.overrideWithValue(media),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(syncStatusProvider, (_, _) {})
      ..read(mediaRepositoryProvider);

    final synced = DateTime(2026, 12, 3, 8);
    changes.add(SyncStatus(lastSyncedAt: synced));
    await pumpEventQueue();
    // The same run told again — while it is still syncing, say: no new sync.
    changes.add(SyncStatus(lastSyncedAt: synced, syncing: true));
    await pumpEventQueue();

    expect(media.refreshed, equals(1));
    expect(media.prefetched, equals(1));
  });

  // Anna's level on a list changed on Ben's phone: the list she has open offers what
  // she may do now, not what she might when it was opened.
  test('a change of access asks the share sheets shown again', () async {
    final changes = StreamController<SyncStatus>.broadcast();
    addTearDown(changes.close);
    final access = _Access();
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        sessionAt(signedInAnna),
        syncRepositoryProvider.overrideWithValue(_Sync(changes.stream)),
        mediaRepositoryProvider.overrideWithValue(_Media()),
        accessRepositoryProvider.overrideWithValue(access),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(syncStatusProvider, (_, _) {})
      ..read(accessRepositoryProvider);

    final synced = DateTime(2026, 12, 3, 8);
    changes.add(SyncStatus(lastSyncedAt: synced));
    await pumpEventQueue();
    expect(access.sheetsRefreshed, equals(0));

    changes.add(SyncStatus(lastSyncedAt: synced, accessChanges: 1));
    await pumpEventQueue();
    // Told again without a new change: nothing asked twice.
    changes.add(SyncStatus(lastSyncedAt: synced, accessChanges: 1));
    await pumpEventQueue();

    expect(access.sheetsRefreshed, equals(1));
  });
}

class _Access implements AccessRepository {
  int sheetsRefreshed = 0;

  @override
  void refreshFailed() {}

  @override
  void refreshSheets() => sheetsRefreshed++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Sync implements SyncRepository {
  _Sync(this.statusChanges);

  @override
  final Stream<SyncStatus> statusChanges;

  @override
  SyncStatus get status => const .new();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Media implements MediaRepository {
  int refreshed = 0;
  int prefetched = 0;

  @override
  void refreshFailed() => refreshed++;

  @override
  Future<void> prefetchThumbnails({DateTime? until}) async => prefetched++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
