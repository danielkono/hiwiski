import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;

import '../core/api/hiwiski_failure.dart';
import '../core/common/app_log.dart';
import '../domain/media/image_unreachable.dart';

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
    // A picture the server does not have is the media repository's: it asks for it
    // again when it may be there (`MediaRepository.refreshFailed`,
    // `refreshMissing`) and notes it once. Asked again here too, after every sync and
    // every return to the app, each one was fetched anew and written into the log
    // again — hundreds of times in minutes for a server that had lost its files.
    if (error is HiwiskiFailure &&
        error.code == FailureCodes.mediaImageNotFound) {
      _failed.remove((context.container, context.provider));
      return;
    }
    _failed.add((context.container, context.provider));
    // By its name alone: a family's argument may be what was searched for.
    final fields = {
      _provider: context.provider.name ?? context.provider.runtimeType,
    };
    // Offline, every screen's server call fails at once and again after each
    // attempt: everyday life on the go, and each error would be written at once.
    // A picture that could not come is the same: its place shows the initials or
    // an empty frame instead. Asked again here, it comes once the device is back.
    if (error is HiwiskiFailure && error.isNetwork ||
        error is ImageUnreachable) {
      AppLog.warning(_offlineEvent, error, null, fields);
    } else {
      AppLog.error(_failedEvent, error, stackTrace, fields);
    }
  }

  static const _failedEvent = 'provider failed';
  static const _offlineEvent = 'provider failed offline';
  static const _provider = 'provider';
  static const _retried = 'providers retried';
  static const _count = 'count';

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
    if (failed.isNotEmpty) AppLog.app(_retried, {_count: failed.length});
    for (final (container, provider) in failed) {
      container.invalidate(provider);
    }
  }
}
