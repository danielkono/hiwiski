import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/app/stores.dart';
import 'package:hiwiski/core/sync/sync_status.dart';
import 'package:hiwiski/data/media/media_repository.dart';
import 'package:hiwiski/data/sync/sync_repository.dart';

import 'support/fakes.dart';

/// A picture another device uploads once this one has given up asking for it tells
/// this device nothing: the next sync here asks again for the pictures that gave up,
/// and keeps the thumbnails of the images new since the last.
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
