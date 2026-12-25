import 'package:meta/meta.dart';

/// The notices above every page that the member has closed, and for how long.
@immutable
class const DismissedNotices({
  /// "Offline" — until the device has been online again: the next time it goes
  /// offline the notice comes back.
  final bool offline = false,

  /// The server version whose "the server is older" notice was closed — it does not
  /// come back for that version.
  final String? olderServer,

  /// The demo's notice — until the page is loaded again.
  final bool demo = false,
});
