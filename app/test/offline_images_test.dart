import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/app/stores.dart';
import 'package:hiwiski/core/api/generated/export.dart' show Handshake;
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/storage/local_image_store.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/sync/outbox.dart';
import 'package:hiwiski/core/sync/sync_status.dart';
import 'package:hiwiski/data/media/media_repository.dart';
import 'package:hiwiski/data/sync/sync_repository.dart';
import 'package:hiwiski/domain/media/image_previews.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **Offline, an image the device does not have is not asked for**, and what the
/// device has of it stands in: the thumbnail it keeps of every image the member can
/// see — fetched after each sync, the new ones since the last list, as many as there
/// is time for.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory cache;
  late HiwiskiDatabase db;
  late LocalSettings settings;
  late _ImageServer server;
  late HiwiskiApi api;
  late MediaRepository media;
  bool online = true;
  List<int>? edges = [384, 512, 640];
  ImagePreviews previews = .small;

  final thumbnail = Uint8List.fromList([7, 7]);
  final preview = Uint8List.fromList([6, 4, 0]);

  setUp(() async {
    cache = Directory.systemTemp.createTempSync('hiwiski-images-test');
    // The image cache lies in the app's cache folder, which a test has not: a
    // folder of its own instead.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => cache.path,
        );
    SharedPreferences.setMockInitialValues({});
    settings = LocalSettings(await SharedPreferences.getInstance());
    db = HiwiskiDatabase(NativeDatabase.memory());
    online = true;
    edges = [384, 512, 640];
    previews = .small;
    server = _ImageServer(thumbnail: thumbnail, preview: preview);
    api = HiwiskiApi(tokens: NoTokens(), baseUrl: 'http://hiwiski.test');
    api.dio.httpClientAdapter = server;
    media = MediaRepository(
      api,
      localImages: LocalImageStore(db),
      outbox: Outbox(db),
      serverless: false,
      settings: settings,
      online: () => online,
      thumbnailEdges: () => edges,
      member: () => 'anna',
      previews: () => previews,
    );
  });

  tearDown(() async {
    await db.close();
    cache.deleteSync(recursive: true);
  });

  group('showing', () {
    test(
      'offline, an image the device does not have is not asked for',
      () async {
        online = false;

        final first = media.watchImage('a', preview: true).first;

        await expectLater(first, throwsA(isA<ImageUnreachable>()));
        // Nor tried again: that waits for a sync to reach the server.
        await pumpEventQueue();
        expect(server.requests, isEmpty);
      },
    );

    test('no answer at all is the same as offline', () async {
      server.down = true;

      await expectLater(
        media.watchImage('a', preview: true).first,
        throwsA(isA<ImageUnreachable>()),
      );
    });

    test('offline, the thumbnail stands in and stays', () async {
      server.ids = ['a'];
      await media.prefetchThumbnails();
      online = false;

      final shown = <Uint8List>[];
      final errors = <Object>[];
      final watching = media
          .watchImage('a', preview: false)
          .listen(shown.add, onError: errors.add);
      addTearDown(watching.cancel);
      await _until(() => shown.isNotEmpty || errors.isNotEmpty);
      // Long enough for an error to follow, which it must not.
      await Future<void>.delayed(_settle);

      expect(shown, equals([thumbnail]));
      expect(errors, isEmpty);
    });

    test('online, the thumbnail shows until the image arrives', () async {
      server.ids = ['a'];
      await media.prefetchThumbnails();
      final arrives = Completer<void>();
      server.wait = arrives.future;

      final shown = <Uint8List>[];
      final watching = media.watchImage('a', preview: true).listen(shown.add);
      addTearDown(watching.cancel);
      await _until(() => shown.isNotEmpty);
      expect(shown, equals([thumbnail]));

      arrives.complete();
      await _until(() => shown.length > 1);
      expect(shown, equals([thumbnail, preview]));
    });

    test('an image on the device comes without a stand-in', () async {
      server.ids = ['a'];
      await media.prefetchThumbnails();
      // Viewed once: now in the cache.
      await media.image('a', preview: true);

      final shown = await media.watchImage('a', preview: true).take(1).toList();

      expect(shown, equals([preview]));
    });
  });

  // A finished sync asks again for the images that failed, and starts the
  // thumbnails, before the status provider has taken the new status: read from there,
  // the device still seemed offline, and the thumbnails waited for the sync after.
  test('back online, images and thumbnails come by themselves', () async {
    final changes = StreamController<SyncStatus>.broadcast();
    addTearDown(changes.close);
    final sync = _Sync(changes.stream)
      ..status = const SyncStatus(online: false);
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        sessionAt(
          signedInAnna.copyWith(
            handshake: const Handshake(
              apiVersion: 'v1',
              serverVersion: '2026.1.16',
              minClientVersion: '2026.1.0',
              setupCompleted: true,
              cleartext: false,
              imageThumbnailEdges: [384, 512, 640],
            ),
          ),
        ),
        syncRepositoryProvider.overrideWithValue(sync),
        databaseProvider.overrideWithValue(db),
        hiwiskiApiProvider.overrideWithValue(api),
        localSettingsProvider.overrideWithValue(settings),
      ],
    );
    addTearDown(container.dispose);
    container.listen(syncStatusProvider, (_, _) {});
    final shown = <Uint8List>[];
    final errors = <Object>[];
    final watching = container
        .read(mediaRepositoryProvider)
        .watchImage('a', preview: true)
        .listen(shown.add, onError: errors.add);
    addTearDown(watching.cancel);
    await _until(() => errors.isNotEmpty);
    expect(errors.single, isA<ImageUnreachable>());
    expect(server.requests, isEmpty);

    // As the engine does it: the new status first, then the news of it.
    server.ids = ['b'];
    sync.status = SyncStatus(lastSyncedAt: DateTime(2026, 12, 4, 9));
    changes.add(sync.status);
    await _until(() => shown.isNotEmpty && server.thumbnails.isNotEmpty);

    expect(shown, equals([preview]));
    expect(server.thumbnails, equals(['b']));
  });

  group('keeping thumbnails', () {
    test('the whole list first, then only what is new since', () async {
      server.ids = ['b', 'a'];
      await media.prefetchThumbnails();

      expect(server.lists, equals([null]));
      // Four at a time: in no set order.
      expect(server.thumbnails, unorderedEquals(['a', 'b']));

      server.ids = ['c'];
      await media.prefetchThumbnails();

      expect(server.lists, equals([null, server.asOf]));
      expect(server.thumbnails, unorderedEquals(['a', 'b', 'c']));
    });

    test('what the device has already is not fetched again', () async {
      server.ids = ['a'];
      await media.prefetchThumbnails();
      await settings.setImageList(null);

      await media.prefetchThumbnails();

      expect(server.lists, equals([null, null]));
      expect(server.thumbnails, equals(['a']));
    });

    test('a run the connection cut off keeps the last one\'s place', () async {
      server
        ..ids = ['b', 'a']
        ..downFor = {'a'};

      await media.prefetchThumbnails();

      expect(settings.imageList, isNull);
      server.downFor = {};
      await media.prefetchThumbnails();
      expect(server.lists, equals([null, null]));
      expect(server.thumbnails, containsAll(['a', 'b']));
    });

    test('out of time, the rest waits for the next run', () async {
      server.ids = ['a'];

      await media.prefetchThumbnails(
        until: clock.now().subtract(const Duration(seconds: 1)),
      );

      expect(server.thumbnails, isEmpty);
      expect(settings.imageList, isNull);
    });

    test(
      'nothing without thumbnails on the server, switched off, or offline',
      () async {
        server.ids = ['a'];

        edges = null;
        await media.prefetchThumbnails();
        edges = [384, 512, 640];
        previews = .off;
        await media.prefetchThumbnails();
        previews = .small;
        online = false;
        await media.prefetchThumbnails();

        expect(server.requests, isEmpty);
      },
    );

    test('another size, another thumbnail, and the old size goes', () async {
      server.ids = ['a'];
      await media.prefetchThumbnails();
      expect(server.edges, equals(['384']));

      previews = .medium;
      await media.prefetchThumbnails();

      // The whole list again, in the new size.
      expect(server.lists, equals([null, null]));
      expect(server.edges, equals(['384', '512']));
      expect(await _cached(cache), equals(['a-thumb512']));
    });

    test(
      'L is the preview: viewed, it is neither fetched nor kept twice',
      () async {
        server.ids = ['a'];
        previews = .large;
        await media.prefetchThumbnails();
        server.requests.clear();

        final shown = await media.image('a', preview: true);

        expect(shown, equals(thumbnail));
        expect(server.requests, isEmpty);
        expect(await _cached(cache), equals(['a-thumb640']));
      },
    );

    test('switched off, the thumbnails go', () async {
      server.ids = ['a'];
      await media.prefetchThumbnails();
      await media.image('b', preview: true);

      await media.dropThumbnails();

      // What was viewed stays.
      expect(await _cached(cache), isNot(contains('a-thumb384')));
      expect(settings.imageList, isNull);
    });

    test('freeing the storage starts the thumbnails over', () async {
      server.ids = ['a'];
      await media.prefetchThumbnails();

      await media.clearCache();
      await media.prefetchThumbnails();

      expect(server.lists, equals([null, null]));
      expect(server.thumbnails, equals(['a', 'a']));
    });
  });
}

/// How long a test waits to see that nothing more comes.
const _settle = Duration(milliseconds: 100);

/// Waits for [done], with real time: the image cache reads and writes files, which
/// the event queue alone does not see through.
Future<void> _until(bool Function() done) async {
  for (int i = 0; i < 800 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// The names of the image cache's files, sorted.
Future<List<String>> _cached(Directory cache) async => [
  for (final entity in cache.listSync(recursive: true))
    if (entity is File) entity.uri.pathSegments.last,
]..sort();

/// The sync as far as the images ask it: where it stands, and every change of that.
class _Sync implements SyncRepository {
  _Sync(this.statusChanges);

  @override
  final Stream<SyncStatus> statusChanges;

  @override
  SyncStatus status = const SyncStatus();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The server's image calls: the list, thumbnails and previews.
class _ImageServer implements HttpClientAdapter {
  _ImageServer({required this.thumbnail, required this.preview});

  final Uint8List thumbnail;
  final Uint8List preview;

  /// The images the list names.
  List<String> ids = [];

  final asOf = '2026-12-04T10:00:00.000Z';

  /// Every request's path, and the lists' `since` and thumbnails' ids apart.
  final requests = <String>[];
  final lists = <String?>[];
  final thumbnails = <String>[];
  final edges = <String?>[];

  /// No answer at all — for every request, or for these thumbnails.
  bool down = false;
  Set<String> downFor = {};

  /// What a preview waits for before it answers.
  Future<void>? wait;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    requests.add(path);
    final segments = options.uri.pathSegments;
    if (down || (segments.length > 3 && downFor.contains(segments[3]))) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    if (path == '/api/v1/images') {
      lists.add(options.uri.queryParameters['since']);
      return .fromString(
        jsonEncode({'ids': ids, 'asOf': asOf}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (path.endsWith('/thumbnail')) {
      thumbnails.add(segments[3]);
      edges.add(options.uri.queryParameters['edge']);
      return .fromBytes(thumbnail, 200);
    }
    await wait;
    return .fromBytes(preview, 200);
  }

  @override
  void close({bool force = false}) {}
}
