import '../../core/storage/local_settings.dart';
import '../../domain/notices/dismissed_notices.dart';
import '../store.dart';

/// Which of the notices above every page the member has closed.
///
/// A notice that stands above every page and cannot be closed takes room on every
/// page for as long as it holds. Closed, each stays away as long as what it says stays
/// true — offline until the device was online again, an older server for its version,
/// the demo's notice for the page load. What outlives a restart is kept on the device.
class NoticeStore extends Store<DismissedNotices> {
  NoticeStore(this._settings)
    : super(
        DismissedNotices(
          offline: _settings.offlineNoticeDismissed,
          olderServer: _settings.olderServerNoticeDismissed,
        ),
      );

  final LocalSettings _settings;

  Future<void> dismissOffline() async {
    if (value.offline) return;
    value = DismissedNotices(
      offline: true,
      olderServer: value.olderServer,
      demo: value.demo,
    );
    await _settings.setOfflineNoticeDismissed(true);
  }

  /// The device reached the server: the next time it is offline, it says so again.
  Future<void> backOnline() async {
    if (!value.offline) return;
    value = DismissedNotices(olderServer: value.olderServer, demo: value.demo);
    await _settings.setOfflineNoticeDismissed(false);
  }

  Future<void> dismissOlderServer(String serverVersion) async {
    if (value.olderServer == serverVersion) return;
    value = DismissedNotices(
      offline: value.offline,
      olderServer: serverVersion,
      demo: value.demo,
    );
    await _settings.setOlderServerNoticeDismissed(serverVersion);
  }

  /// Kept in memory only: the page loaded again shows it again.
  void dismissDemo() => value = DismissedNotices(
    offline: value.offline,
    olderServer: value.olderServer,
    demo: true,
  );
}
