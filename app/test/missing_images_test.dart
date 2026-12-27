import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/core/api/hiwiski_failure.dart';
import 'package:hiwiski/core/common/app_log.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/storage/local_image_store.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/sync/outbox.dart';
import 'package:hiwiski/data/media/media_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/collected_log.dart';
import 'support/fakes.dart';

/// **An image the server does not have is asked for again only where it may be there
/// now**, and noted in the app log once. One whose file the server has lost waits
/// for a restore, or an hour; one the member could not see, or not yet, for the
/// server to list it or the member's shares to change. Asked anew with every sync
/// and every return to the app, a server that had lost its pictures was sent
/// hundreds of requests within minutes, each one an error in the log.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory cache;
  late HiwiskiDatabase db;
  late _Server server;
  late MediaRepository media;
  late CollectedLog log;
  late DateTime now;

  setUp(() async {
    cache = Directory.systemTemp.createTempSync('hiwiski-missing-test');
    // The image cache lies in the app's cache folder, which a test has not: a
    // folder of its own instead.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => cache.path,
        );
    SharedPreferences.setMockInitialValues({});
    final settings = LocalSettings(await SharedPreferences.getInstance());
    db = HiwiskiDatabase(NativeDatabase.memory());
    server = _Server();
    final api = HiwiskiApi(tokens: NoTokens(), baseUrl: 'http://hiwiski.test');
    api.dio.httpClientAdapter = server;
    media = MediaRepository(
      api,
      localImages: LocalImageStore(db),
      outbox: Outbox(db),
      serverless: false,
      settings: settings,
      // The thumbnail kept (S) is not the preview: one asked for again comes from
      // the server, not from the thumbnails.
      thumbnailEdges: () => [384, 512, 640],
      member: () => 'anna',
    );
    log = CollectedLog();
    AppLog.attach(log);
    now = DateTime.utc(2026, 12, 26, 21, 52);
  });

  tearDown(() async {
    AppLog.attach(null);
    await db.close();
    cache.deleteSync(recursive: true);
  });

  /// What the app log says of the images the server did not have.
  List<Map<String, Object?>> notes() => [
    for (final event in log.events)
      if (event.event == 'image missing on the server') event.fields,
  ];

  /// Shows [id] as a preview, as a page does, until the test ends.
  ({List<Uint8List> shown, List<Object> errors}) show(String id) {
    final shown = <Uint8List>[];
    final errors = <Object>[];
    final watching = media
        .watchImage(id, preview: true)
        .listen(shown.add, onError: errors.add);
    addTearDown(watching.cancel);
    return (shown: shown, errors: errors);
  }

  test('a lost file is asked for once, however often it is shown', () {
    return withClock(Clock(() => now), () async {
      server.missing['a'] = _Server.fileGone;
      final first = show('a');
      await _until(() => first.errors.isNotEmpty);

      // A sync, another, and the page opened again.
      media.refreshFailed();
      media.refreshFailed();
      await expectLater(
        media.watchImage('a', preview: true).first,
        throwsA(isA<HiwiskiFailure>()),
      );
      await Future<void>.delayed(_settle);

      expect(server.fetches, equals(['a']));
      expect(
        notes(),
        equals([
          {'id': 'a', 'preview': true, 'reason': 'file_gone'},
        ]),
      );
    });
  });

  test('an hour later it is asked for once more, and shown once back', () {
    return withClock(Clock(() => now), () async {
      server.missing['a'] = _Server.fileGone;
      final shown = show('a');
      await _until(() => shown.errors.isNotEmpty);

      now = now.add(MediaRepository.missingFor);
      media.refreshFailed();
      await _until(() => server.fetches.length > 1);
      // Still lost: the next hour starts, and it is not noted twice.
      media.refreshFailed();
      await Future<void>.delayed(_settle);
      expect(server.fetches, equals(['a', 'a']));
      expect(notes(), hasLength(1));

      server.missing.clear();
      now = now.add(MediaRepository.missingFor);
      media.refreshFailed();
      await _until(() => shown.shown.isNotEmpty);

      expect(shown.shown, equals([_Server.picture]));
    });
  });

  test('a restore asks again for every lost file', () {
    return withClock(Clock(() => now), () async {
      server.missing['a'] = _Server.fileGone;
      final shown = show('a');
      await _until(() => shown.errors.isNotEmpty);

      server.missing.clear();
      media.forgetGone();
      await _until(() => shown.shown.isNotEmpty);

      expect(server.fetches, equals(['a', 'a']));
      expect(shown.shown, equals([_Server.picture]));
    });
  });

  // Another device uploads a picture only after its own sync: this one asked too
  // early, and hears of it from the server's list of images.
  test('one not there yet is asked again once the server lists it', () {
    return withClock(Clock(() => now), () async {
      server.missing['a'] = _Server.notThere;
      final shown = show('a');
      await _until(() => shown.errors.isNotEmpty);

      server.missing.clear();
      // Another picture listed: no reason to ask for this one.
      media.refreshMissing(['b']);
      await Future<void>.delayed(_settle);
      expect(server.fetches, equals(['a']));

      server.ids = ['a'];
      await media.prefetchThumbnails();
      await _until(() => shown.shown.isNotEmpty);

      expect(server.fetches, equals(['a', 'a']));
      expect(shown.shown, equals([_Server.picture]));
      expect(
        notes(),
        equals([
          {'id': 'a', 'preview': true, 'reason': 'not_there'},
        ]),
      );
    });
  });

  // A pull that changed the member's shares ends a sync too: both ask in the same
  // moment, and the picture was fetched twice, using up one of its rounds.
  test('a sync that also changed the shares asks once', () {
    return withClock(Clock(() => now), () async {
      server.missing['a'] = _Server.notThere;
      final shown = show('a');
      await _until(() => shown.errors.isNotEmpty);

      server.missing.clear();
      media.refreshMissing();
      media.refreshFailed();
      await _until(() => shown.shown.isNotEmpty);
      await Future<void>.delayed(_settle);

      expect(server.fetches, equals(['a', 'a']));
    });
  });

  test(
    'a change of shares asks again for what was hidden, not what is lost',
    () {
      return withClock(Clock(() => now), () async {
        server.missing
          ..['lost'] = _Server.fileGone
          ..['hidden'] = _Server.notThere;
        final lost = show('lost');
        final hidden = show('hidden');
        await _until(() => lost.errors.isNotEmpty && hidden.errors.isNotEmpty);

        server.missing.remove('hidden');
        media.refreshMissing();
        await _until(() => hidden.shown.isNotEmpty);
        await Future<void>.delayed(_settle);

        expect(server.fetches.where((id) => id == 'lost'), hasLength(1));
        expect(hidden.shown, equals([_Server.picture]));
      });
    },
  );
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

/// The server's image calls, with images it has no file of or does not show.
class _Server implements HttpClientAdapter {
  /// What the server answers for the images it does not have, by id: the parameter
  /// its `media.image_not_found` names.
  final missing = <String, String>{};

  /// The server knows the image but has lost its file.
  static const fileGone = 'file';

  /// No such image for this member: not visible, or not uploaded yet.
  static const notThere = 'id';

  static final picture = Uint8List.fromList([1, 2, 3]);

  /// The images the list names.
  List<String> ids = [];

  /// The id of every image asked for, the list and the thumbnails aside.
  final fetches = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    if (path == '/api/v1/images') {
      return .fromString(
        jsonEncode({'ids': ids, 'asOf': '2026-12-26T21:52:00.000Z'}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (path.endsWith('/thumbnail')) return .fromBytes(picture, 200);
    final id = options.uri.pathSegments[3];
    fetches.add(id);
    if (missing[id] case final param?) {
      return .fromBytes(
        utf8.encode(
          jsonEncode({
            'code': FailureCodes.mediaImageNotFound,
            'params': {param: param == fileGone ? 'f0/$id' : id},
          }),
        ),
        404,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return .fromBytes(picture, 200);
  }

  @override
  void close({bool force = false}) {}
}
