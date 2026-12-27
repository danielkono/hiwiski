import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/failed_providers.dart';
import 'package:hiwiski/core/api/hiwiski_failure.dart';
import 'package:hiwiski/core/common/app_log.dart';
import 'package:hiwiski/core/storage/app_log_recorder.dart';
import 'package:hiwiski/core/storage/log_files.dart';
import 'package:hiwiski/domain/media/image_unreachable.dart';

/// **A failure that passed does not stay on the screen.** What failed is asked again
/// when the cause may be gone; what answered is left alone.
void main() {
  late FailedProviders failed;
  late ProviderContainer container;

  setUp(() {
    failed = FailedProviders();
    container = ProviderContainer(retry: noRetry, observers: [failed]);
  });

  tearDown(() => container.dispose());

  test('a provider that failed answers after a retry', () async {
    int runs = 0;
    final flaky = FutureProvider<int>((ref) async {
      runs++;
      if (runs == 1) throw StateError('database is locked');
      return 42;
    });
    container.listen(flaky, (_, _) {});

    await expectLater(container.read(flaky.future), throwsStateError);
    expect(failed.count, equals(1));

    failed.retry();
    expect(await container.read(flaky.future), equals(42));
    expect(failed.count, equals(0));
  });

  test('one that fails again is noted again', () async {
    final broken = FutureProvider<int>(
      (ref) async => throw StateError('still broken'),
    );
    container.listen(broken, (_, _) {});
    await expectLater(container.read(broken.future), throwsStateError);

    failed.retry();
    await expectLater(container.read(broken.future), throwsStateError);
    expect(failed.count, equals(1));
  });

  test('a provider that answered is not built again', () async {
    int runs = 0;
    final fine = FutureProvider<int>((ref) async => ++runs);
    final broken = FutureProvider<int>(
      (ref) async => throw StateError('broken'),
    );
    container
      ..listen(fine, (_, _) {})
      ..listen(broken, (_, _) {});
    expect(await container.read(fine.future), equals(1));
    await expectLater(container.read(broken.future), throwsStateError);

    failed.retry();
    await expectLater(container.read(broken.future), throwsStateError);
    expect(await container.read(fine.future), equals(1));
    expect(runs, equals(1));
  });

  test('a provider nobody watches any more is forgotten', () async {
    final broken = FutureProvider.autoDispose<int>(
      (ref) async => throw StateError('broken'),
    );
    final subscription = container.listen(broken, (_, _) {});
    await expectLater(container.read(broken.future), throwsStateError);
    expect(failed.count, equals(1));

    subscription.close();
    await container.pump();
    expect(failed.count, equals(0));
  });

  group('into the app log', () {
    late AppLogRecorder log;

    setUp(() {
      log = AppLogRecorder(
        files: MemoryLogFiles(),
        engine: .app,
        settings: const AppLogSettings(enabled: true),
      );
      AppLog.attach(log);
    });
    tearDown(() => AppLog.attach(null));

    test('a failure goes in as an error, under the provider\'s name', () async {
      final broken = FutureProvider<int>(
        (ref) async => throw StateError('database is locked'),
        name: 'todoListProvider',
      );
      container.listen(broken, (_, _) {});
      await expectLater(container.read(broken.future), throwsStateError);

      final entry = (await log.read()).single;
      expect(entry.kind, equals('error'));
      expect(entry.fields, equals({'provider': 'todoListProvider'}));
      expect(entry.reference, isNotNull);
    });

    test('offline is a warning: everyday life, not a failure', () async {
      final away = FutureProvider<int>(
        (ref) async => throw const HiwiskiFailure.network(),
      );
      container.listen(away, (_, _) {});
      await expectLater(
        container.read(away.future),
        throwsA(isA<HiwiskiFailure>()),
      );

      expect((await log.read()).single.kind, equals('warning'));
    });

    test('so is an image that could not come', () async {
      final picture = FutureProvider<int>(
        (ref) async => throw const ImageUnreachable(),
      );
      container.listen(picture, (_, _) {});
      await expectLater(
        container.read(picture.future),
        throwsA(isA<ImageUnreachable>()),
      );

      expect((await log.read()).single.kind, equals('warning'));
      // Asked again once the device is back, like any other.
      expect(failed.count, equals(1));
    });

    // The media repository asks for a picture the server does not have again when it
    // may be there, and notes it once: asked again here too, a server that had lost
    // its files was sent hundreds of requests in minutes, each an error.
    test(
      'a picture the server does not have is left to the media repository',
      () async {
        final lost = FutureProvider<int>(
          (ref) async => throw const HiwiskiFailure(
            code: FailureCodes.mediaImageNotFound,
            params: {'file': 'f0/1a2b'},
            status: 404,
          ),
        );
        container.listen(lost, (_, _) {});
        await expectLater(container.read(lost.future), throwsException);

        expect(await log.read(), isEmpty);
        expect(failed.count, equals(0));
      },
    );

    // A constant is the same object every time it is thrown: remembered for good,
    // it was recorded the first time only, and every later failure went unseen.
    test('the same error object, a while later, is a new entry', () async {
      DateTime now = DateTime.utc(2026, 12, 26, 18);
      await withClock(Clock(() => now), () async {
        final first = AppLog.error('image failed', const _Constant());
        // Reported again at once — by a provider built on the first one.
        expect(
          AppLog.error('provider failed', const _Constant()),
          equals(first),
        );

        now = now.add(const Duration(seconds: 6));
        final again = AppLog.error('image failed', const _Constant());
        expect(again, allOf(isNotNull, isNot(equals(first))));

        // The screen asks on every build: it keeps the last one, however long
        // it is shown — as long as the log keeps its entry.
        now = now.add(const Duration(minutes: 10));
        expect(AppLog.referenceOf(const _Constant()), equals(again));
        now = now.add(log.keeps);
        final shown = AppLog.referenceOf(const _Constant());
        expect(shown, allOf(isNotNull, isNot(equals(again))));
        expect(AppLog.referenceOf(const _Constant()), equals(shown));

        expect(
          [for (final entry in await log.read()) entry.reference],
          // The two before are older than the log keeps.
          contains(shown),
        );
      });
    });
  });
}

/// Thrown as a constant, like the errors the app throws for what is expected.
class _Constant implements Exception {
  const _Constant();
}
