import '../../core/common/app_log.dart';
import '../../core/common/log_record.dart';
import '../../core/storage/app_log_recorder.dart';
import '../../core/storage/local_settings.dart';
import '../store.dart';

/// This device's app log: what it records — kept on the device, never synced — and
/// what it holds.
///
/// A sign-out keeps the log: what led up to it is often what is looked for. It goes
/// with "Delete" on its page and with deleting everything on a device used without a
/// server.
class AppLogStore extends Store<AppLogSettings> {
  AppLogStore({required this._settings, required AppLogRecorder recorder})
    : _recorder = recorder,
      super(recorder.settings);

  final LocalSettings _settings;
  final AppLogRecorder _recorder;

  Future<void> setEnabled(bool enabled) =>
      _change(value.copyWith(enabled: enabled));

  Future<void> setRetention(Duration retention) =>
      _change(value.copyWith(retention: retention));

  Future<void> setKind(LogKind kind, bool recorded) => _change(
    value.copyWith(
      kinds: {
        for (final known in LogKind.values)
          if (known == kind ? recorded : value.kinds.contains(known)) known,
      },
    ),
  );

  Future<void> _change(AppLogSettings next) async {
    if (next == value) return;
    final wasOn = value.enabled;
    // Said while the log still records: switched off, this is its last entry.
    if (wasOn) _record(next);
    value = next;
    await _recorder.apply(next);
    // Switched on, the first entry after the header.
    if (!wasOn) _record(next);
    await _settings.setAppLog(next);
  }

  static void _record(AppLogSettings settings) => AppLog.app(_changed, {
    _enabled: settings.enabled,
    _retention: settings.retention,
    _kinds: [for (final kind in settings.kinds) kind],
  });

  static const _changed = 'app_log.settings';
  static const _enabled = 'enabled';
  static const _retention = 'retention';
  static const _kinds = 'kinds';

  /// Every entry within reach, oldest first.
  Future<List<LogRecord>> entries() => _recorder.read();

  /// Writes what is still buffered — before the app goes to the background, where
  /// it may be ended without another word.
  Future<void> flush() => _recorder.flush();

  Future<void> clear() => _recorder.clear();
}
