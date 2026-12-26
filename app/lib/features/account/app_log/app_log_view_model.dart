import 'package:meta/meta.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../app/stores.dart';
import '../../../core/common/app_log.dart';

part 'app_log_view_model.g.dart';

/// Account → App log: whether this device records what the app does, what of it, and
/// for how long.
@immutable
class const AppLogState({required final AppLogSettings settings});

@riverpod
class AppLogViewModel extends _$AppLogViewModel {
  @override
  AppLogState build() => .new(settings: ref.watch(appLogSettingsProvider));

  Future<void> setEnabled(bool enabled) =>
      ref.read(appLogStoreProvider).setEnabled(enabled);

  Future<void> setRetention(Duration retention) =>
      ref.read(appLogStoreProvider).setRetention(retention);

  Future<void> setKind(LogKind kind, bool recorded) =>
      ref.read(appLogStoreProvider).setKind(kind, recorded);

  Future<void> clear() => ref.read(appLogStoreProvider).clear();
}
