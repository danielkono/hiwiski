import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/components/rich_text/view/rich_image.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/core/api/hiwiski_failure.dart';
import 'package:hiwiski/core/common/app_log.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/storage/local_image_store.dart';
import 'package:hiwiski/core/sync/outbox.dart';
import 'package:hiwiski/core/theme/hiwiski_symbols.dart';
import 'package:hiwiski/data/media/media_repository.dart';
import 'package:hiwiski/data/query.dart';

import 'support/collected_log.dart';
import 'support/fakes.dart';

/// A watched answer that failed is asked for again — a picture another device
/// uploads only after its element arrived here was shown as failed until a reload.
void main() {
  test('a failure is told at once and tried again while watched', () async {
    int asked = 0;
    final query = Query<String, int>((_) async {
      asked++;
      if (asked < 3) throw const HiwiskiFailure(code: 'not.yet');
      return 42;
    }, retryAfter: (_, tries) => tries <= 5 ? Duration.zero : null);
    final seen = <Object>[];
    final watching = query.watch('a').listen(seen.add, onError: seen.add);
    addTearDown(watching.cancel);

    await pumpEventQueue();

    expect(asked, equals(3));
    // Each failure as it came, then the answer in its place.
    expect(seen, hasLength(3));
    expect(seen.take(2), everyElement(isA<HiwiskiFailure>()));
    expect(seen.last, equals(42));
  });

  testWidgets('an image not there yet says so, and shows once it comes', (
    tester,
  ) async {
    final media = _Media();
    await tester.pumpWidget(
      ProviderScope(
        retry: noRetry,
        overrides: [mediaRepositoryProvider.overrideWithValue(media)],
        child: const Directionality(
          textDirection: .ltr,
          child: RichImage(imageId: 'picture'),
        ),
      ),
    );
    await tester.pump();

    // Not a spinner for the minutes the tries take: the failure, at once.
    expect(find.byIcon(HiwiskiSymbols.errorOutline), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    media.uploaded = true;
    // The first wait is a second, up to a quarter longer by chance.
    await tester.pump(const Duration(milliseconds: 1250));
    await tester.pump();

    expect(media.asked, equals(2));
    expect(find.byIcon(HiwiskiSymbols.errorOutline), findsNothing);
    expect(find.byType(RawImage), findsOneWidget);
  });

  test('once the tries give up, nothing more is asked for', () async {
    int asked = 0;
    final query = Query<String, int>((_) async {
      asked++;
      throw const HiwiskiFailure(code: 'gone');
    }, retryAfter: (_, tries) => tries <= 2 ? Duration.zero : null);
    final seen = <Object>[];
    final watching = query.watch('a').listen(seen.add, onError: seen.add);
    addTearDown(watching.cancel);

    await pumpEventQueue();

    expect(asked, equals(3));
    expect(seen, hasLength(3));
    expect(seen, everyElement(isA<HiwiskiFailure>()));
  });

  test('nobody watching, nothing is asked for again', () async {
    int asked = 0;
    final query = Query<String, int>((_) async {
      asked++;
      throw const HiwiskiFailure(code: 'not.yet');
    }, retryAfter: (_, _) => Duration.zero);
    final watching = query.watch('a').listen((_) {}, onError: (_) {});
    await watching.cancel();

    await pumpEventQueue();

    expect(asked, lessThanOrEqualTo(1));
  });

  test('an image is asked for again while it may still come', () {
    const missing = HiwiskiFailure(
      code: FailureCodes.mediaImageNotFound,
      status: 404,
    );
    final waits = [
      for (int tries = 1; tries <= 8; tries++)
        imageRetryAfter(missing, tries, spread: 0),
    ];
    // Ever less often, up to a while between two.
    expect(waits.first, equals(const Duration(seconds: 1)));
    expect(waits.last, equals(const Duration(seconds: 30)));
    expect(imageRetryAfter(missing, 13), isNull);
    expect(imageRetryAfter(const HiwiskiFailure.network(), 1), isNotNull);
    expect(
      imageRetryAfter(const HiwiskiFailure(code: 'server', status: 503), 1),
      isNotNull,
    );
    // As it really comes: the image endpoint answers with bytes, its error too.
    final request = RequestOptions(path: '/api/v1/images/x');
    final notUploadedYet = DioException.badResponse(
      statusCode: 404,
      requestOptions: request,
      response: Response(
        requestOptions: request,
        statusCode: 404,
        data: utf8.encode('{"code":"media.image_not_found"}'),
      ),
    );
    expect(imageRetryAfter(notUploadedYet, 1), isNotNull);
    // Not allowed to see it: no use asking again.
    expect(
      imageRetryAfter(const HiwiskiFailure(code: 'forbidden', status: 403), 1),
      isNull,
    );
  });

  test('an image whose connection broke off is asked for again', () {
    final request = RequestOptions(path: '/api/v1/images/x');
    // As Dio reports a connection that closed while the picture came, or one a
    // phone back from the background found gone: no answer, and no network error.
    for (final cause in [
      const HttpException('Connection closed while receiving data'),
      const SocketException('Software caused connection abort'),
    ]) {
      final broken = DioException(requestOptions: request, error: cause);
      expect(broken.type, equals(DioExceptionType.unknown));
      expect(HiwiskiFailure.from(broken).isNetwork, isFalse);

      expect(imageRetryAfter(broken, 1), isNotNull);
      expect(imageRetryAfter(broken, 13), isNull);
    }
  });

  // A server that lost its files answers the same every time: only a restore, or an
  // administrator putting them back, changes that.
  test('a picture whose file the server lost is not asked for again', () {
    const lost = HiwiskiFailure(
      code: FailureCodes.mediaImageNotFound,
      params: {'file': 'f0/1a2b'},
      status: 404,
    );
    const notThere = HiwiskiFailure(
      code: FailureCodes.mediaImageNotFound,
      params: {'id': '0198'},
      status: 404,
    );

    expect(imageRetryAfter(lost, 1), isNull);
    expect(imageRetryAfter(notThere, 1), isNotNull);
  });

  // The device still took itself for online when the connection went: the picture
  // is asked for again, and nothing is written as an error of the device.
  test('an image that could not come is no error in the app log', () {
    final log = CollectedLog();
    AppLog.attach(log);
    addTearDown(() => AppLog.attach(null));

    expect(imageRetryAfter(const ImageUnreachable(), 1), isNotNull);
    expect(imageRetryAfter(StateError('decoder'), 1), isNotNull);

    expect(log.events, isEmpty);
  });

  test('the waits are spread a little, never shorter', () {
    const missing = HiwiskiFailure(
      code: FailureCodes.mediaImageNotFound,
      status: 404,
    );
    expect(
      imageRetryAfter(missing, 1, spread: 0.5),
      equals(const Duration(milliseconds: 1125)),
    );
    expect(
      imageRetryAfter(missing, 8, spread: 1),
      equals(const Duration(milliseconds: 37500)),
    );
    for (int i = 0; i < 50; i++) {
      final wait = imageRetryAfter(missing, 1)!;
      expect(wait, greaterThanOrEqualTo(const Duration(seconds: 1)));
      expect(wait, lessThanOrEqualTo(const Duration(milliseconds: 1250)));
    }
  });

  group('refreshFailed', () {
    test('starts the tries again, as often as allowed', () async {
      int asked = 0;
      final query = Query<String, int>((_) async {
        asked++;
        throw const HiwiskiFailure(code: 'not.yet');
      }, retryAfter: (_, tries) => tries <= 1 ? Duration.zero : null);
      final watching = query.watch('a').listen((_) {}, onError: (_) {});
      addTearDown(watching.cancel);
      await pumpEventQueue();
      // The first fetch and its one try.
      expect(asked, equals(2));

      for (int sync = 0; sync < 5; sync++) {
        query.refreshFailed(rounds: 2);
        await pumpEventQueue();
      }

      // Two rounds, each a fetch and its try; the syncs after them ask nothing.
      expect(asked, equals(6));
    });

    test('an answer gives the rounds back', () async {
      bool there = false;
      int asked = 0;
      final query = Query<String, int>((_) async {
        asked++;
        if (!there) throw const HiwiskiFailure(code: 'not.yet');
        return asked;
      });
      final watching = query.watch('a').listen((_) {}, onError: (_) {});
      addTearDown(watching.cancel);
      await pumpEventQueue();

      query.refreshFailed(rounds: 1);
      await pumpEventQueue();
      expect(asked, equals(2));

      // Came, then failed again — after a refresh, say: it has its round anew.
      there = true;
      query.refresh('a');
      await pumpEventQueue();
      there = false;
      query.refresh('a');
      await pumpEventQueue();
      final before = asked;
      query.refreshFailed(rounds: 1);
      await pumpEventQueue();

      expect(asked, equals(before + 1));
    });

    testWidgets('leaves one whose next try is waiting to it', (tester) async {
      int asked = 0;
      final query = Query<String, int>((_) async {
        asked++;
        throw const HiwiskiFailure(code: 'not.yet');
      }, retryAfter: (_, tries) => const Duration(seconds: 10));
      final watching = query.watch('a').listen((_) {}, onError: (_) {});
      await tester.pump();
      expect(asked, equals(1));

      query.refreshFailed(rounds: 3);
      await tester.pump();
      expect(asked, equals(1));

      await tester.pump(const Duration(seconds: 10));
      expect(asked, equals(2));
      // Not awaited: a cancel awaited in a widget test keeps the test from ending.
      unawaited(watching.cancel());
      await tester.pump();
    });

    testWidgets(
      'asks for each after its own wait, and not once nobody watches',
      (tester) async {
        final asked = <String>[];
        final query = Query<String, int>((key) async {
          asked.add(key);
          throw const HiwiskiFailure(code: 'not.yet');
        });
        final a = query.watch('a').listen((_) {}, onError: (_) {});
        final b = query.watch('b').listen((_) {}, onError: (_) {});
        await tester.pump();
        asked.clear();

        final waits = [
          const Duration(milliseconds: 300),
          const Duration(milliseconds: 900),
        ];
        query.refreshFailed(spread: () => waits.removeAt(0));
        await tester.pump(const Duration(milliseconds: 500));
        expect(asked, equals(['a']));

        // Gone before its wait was over: nothing is fetched for it.
        unawaited(b.cancel());
        await tester.pump(const Duration(seconds: 1));
        expect(asked, equals(['a']));
        unawaited(a.cancel());
        await tester.pump();
      },
    );
  });
}

/// A picture the server has only once it is [uploaded].
class _Media extends MediaRepository {
  _Media()
    : super(
        HiwiskiApi(tokens: NoTokens(), baseUrl: 'http://hiwiski.test'),
        localImages: LocalImageStore(_unused),
        outbox: Outbox(_unused),
        serverless: false,
      );

  /// Never opened: the fake answers every image itself.
  static final _unused = HiwiskiDatabase(NativeDatabase.memory());

  bool uploaded = false;
  int asked = 0;

  @override
  Future<Uint8List> image(String id, {required bool preview}) async {
    asked++;
    if (!uploaded) {
      throw const HiwiskiFailure(
        code: FailureCodes.mediaImageNotFound,
        status: 404,
      );
    }
    return _pixel;
  }
}

/// A 1×1 transparent PNG.
final _pixel = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, //
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00, //
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, //
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, //
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);
