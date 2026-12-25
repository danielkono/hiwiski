import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;

/// The providers whose last answer was an error — so that they can be asked again.
///
/// The app does not retry a failed provider by itself (`noRetry`), and a provider over
/// the local database only runs again when a table it reads changes. A failure that
/// passed — a database that did not open for a moment, a server that was down — so
/// left its screen on the error until the app was force-quit: the start page showed
/// three errors and nothing else, and every area did the same. They are asked again
/// on the occasions where the cause may well be gone: the app comes back to the
/// foreground, a sync reached the server, or "Try again" on any error.
///
/// Only what failed is asked again, never everything: a provider that answers has
/// state a rebuild would throw away.
final class FailedProviders extends ProviderObserver {
  final _failed = <(ProviderContainer, ProviderBase<Object?>)>{};

  /// How many providers are failed now — for the tests.
  int get count => _failed.length;

  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    _failed.add((context.container, context.provider));
  }

  @override
  void didUpdateProvider(
    ProviderObserverContext context,
    Object? previousValue,
    Object? newValue,
  ) {
    // Loading is no answer yet: a provider asked again stays failed until it has
    // answered. A provider that threw reports `null` here, and its failure apart.
    if (newValue == null ||
        newValue is AsyncLoading ||
        newValue is AsyncError) {
      return;
    }
    _failed.remove((context.container, context.provider));
  }

  @override
  void didUnmountProvider(ProviderObserverContext context) {
    _failed.remove((context.container, context.provider));
  }

  @override
  void didDisposeProviderContainer(ProviderContainer container) {
    _failed.removeWhere((entry) => entry.$1 == container);
  }

  /// Asks every failed provider again. One that fails once more is noted again.
  void retry() {
    final failed = [..._failed];
    _failed.clear();
    for (final (container, provider) in failed) {
      container.invalidate(provider);
    }
  }
}
