import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/failed_providers.dart';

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
}
