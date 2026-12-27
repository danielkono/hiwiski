import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

/// What the app log records. The member switches each kind on by itself
/// (Account › App log); nothing is recorded before the log is switched on.
///
/// **No content, ever.** An entry names what happened and to which id — a page
/// opened by its route pattern, a change by its entity type and field names, a
/// request by its path pattern — never a title, a text, a name, a password or the
/// server's address (`docs/development/app.md`, "The app log").
enum LogKind {
  /// What failed: an uncaught exception, a provider that failed, a database that did
  /// not open, an error shown on screen.
  error,

  /// What went wrong and was handled: an image not cached, a reminder not scheduled.
  warning,

  /// What the member did: a page or a dialog opened, a change saved.
  action,

  /// The sync: a run's start and end, offline, a snapshot, a failure.
  sync,

  /// Every request to the server: method, path pattern, status, duration.
  network,

  /// The app itself: its start, foreground and background, background runs, the
  /// database being opened or migrated.
  app,
}

/// Which engine wrote an entry: the app, or a sync the system started without it.
enum LogEngine { app, background }

/// How far back the log reaches; older entries are deleted.
const appLogRetentions = [
  Duration(minutes: 15),
  Duration(hours: 1),
  Duration(hours: 6),
  Duration(days: 1),
  Duration(days: 3),
  Duration(days: 7),
];

/// What this device's app log records, and for how long. Kept on the device only:
/// another device of the same member is another case to look at.
@immutable
class const AppLogSettings({
  final bool enabled = false,
  final Duration retention = const Duration(hours: 1),
  final Set<LogKind> kinds = allLogKinds,
}) {
  /// Whether an entry of [kind] is written now.
  bool records(LogKind kind) => enabled && kinds.contains(kind);

  AppLogSettings copyWith({
    bool? enabled,
    Duration? retention,
    Set<LogKind>? kinds,
  }) => .new(
    enabled: enabled ?? this.enabled,
    retention: retention ?? this.retention,
    kinds: kinds ?? this.kinds,
  );

  @override
  bool operator ==(Object other) =>
      other is AppLogSettings &&
      other.enabled == enabled &&
      other.retention == retention &&
      setEquals(other.kinds, kinds);

  @override
  int get hashCode =>
      Object.hash(enabled, retention, Object.hashAllUnordered(kinds));
}

/// Every kind: what a log just switched on records.
const allLogKinds = {
  LogKind.error,
  LogKind.warning,
  LogKind.action,
  LogKind.sync,
  LogKind.network,
  LogKind.app,
};

/// One entry on its way into the log.
@immutable
class const LogEvent({
  required final LogKind kind,

  /// What happened, in fixed English words — never with content in it.
  required final String event,

  /// Ids, counts, codes, durations. A value of another type is written as its type's
  /// name only, so an object's text can never slip into the log.
  final Map<String, Object?> fields = const {},
  final Object? error,
  final StackTrace? stack,

  /// The short id an error's text on screen names, to find its entry.
  final String? reference,
});

/// Where the entries go: the recorder the composition root attaches.
abstract interface class LogSink {
  bool records(LogKind kind);

  void add(LogEvent event);

  /// How long an entry is kept: a reference older than that may lead to nothing.
  Duration get keeps;
}

/// The app log, reachable from every layer: a service, a repository and a view all
/// report what they handled without being handed a logger. Without a sink attached
/// — in tests, in the demo, before the member switched it on — every call costs a
/// null check and writes nothing.
abstract final class AppLog {
  static LogSink? _sink;

  /// The reference each error was last recorded under, and when: one error is shown
  /// in several places at once — the page, the header, the banner —, and each asks
  /// for its reference.
  static final _references =
      Expando<({String reference, DateTime at, int generation})>(
        'app log reference',
      );

  /// Increased by [forgetReferences]: a reference remembered under an earlier one
  /// belongs to a log that was deleted.
  static int _generation = 0;

  /// How long the same error object counts as one occurrence. One failure reaches
  /// several handlers within moments — a provider and those built on it, the sync
  /// and the screen. An error that is a constant, such as an image that could not
  /// come, is the same object every time it happens: remembered for good, every
  /// later time went unrecorded.
  static const _sameOccurrence = Duration(seconds: 5);
  static final _random = Random();

  /// Sets where entries go; `null` stops recording.
  static void attach(LogSink? sink) => _sink = sink;

  /// The log was deleted: the references remembered for errors lead to nothing, and
  /// an error still shown is recorded anew the next time it is asked for.
  static void forgetReferences() => _generation++;

  static ({String reference, DateTime at})? _known(Object error) {
    final known = _references[error];
    return known != null && known.generation == _generation
        ? (reference: known.reference, at: known.at)
        : null;
  }

  static bool records(LogKind kind) => _sink?.records(kind) ?? false;

  static void action(String event, [Map<String, Object?> fields = const {}]) =>
      _add(LogEvent(kind: .action, event: event, fields: fields));

  static void sync(String event, [Map<String, Object?> fields = const {}]) =>
      _add(LogEvent(kind: .sync, event: event, fields: fields));

  static void network(String event, [Map<String, Object?> fields = const {}]) =>
      _add(LogEvent(kind: .network, event: event, fields: fields));

  static void app(String event, [Map<String, Object?> fields = const {}]) =>
      _add(LogEvent(kind: .app, event: event, fields: fields));

  /// Something went wrong and was handled. Also printed to the console, as these
  /// messages always were.
  static void warning(
    String event, [
    Object? error,
    StackTrace? stack,
    Map<String, Object?> fields = const {},
  ]) {
    debugPrint(error == null ? 'hiwiski: $event' : 'hiwiski: $event: $error');
    _add(
      LogEvent(
        kind: .warning,
        event: event,
        fields: fields,
        error: error,
        stack: stack,
      ),
    );
  }

  /// Records [error] — once, however often it is reported within a few moments —
  /// and returns its reference, or `null` while errors are not recorded.
  static String? error(
    String event,
    Object error, [
    StackTrace? stack,
    Map<String, Object?> fields = const {},
  ]) {
    final tracked = _tracked(error);
    final now = clock.now();
    if (tracked) {
      if (_known(error) case final known?
          when now.difference(known.at) < _sameOccurrence) {
        return known.reference;
      }
    }
    if (kDebugMode) debugPrint('hiwiski: $event: $error');
    final sink = _sink;
    if (sink == null || !sink.records(.error)) return null;
    final reference = _newReference();
    if (tracked) {
      _references[error] = (
        reference: reference,
        at: now,
        generation: _generation,
      );
    }
    sink.add(
      LogEvent(
        kind: .error,
        event: event,
        fields: fields,
        error: error,
        stack: stack,
        reference: reference,
      ),
    );
    return reference;
  }

  /// The reference of an error shown on screen: the one it was last recorded under
  /// where it happened, or a new entry now. However long ago that was, as long as
  /// the log keeps it: the screen asks again on every build, and an error shown for
  /// a while keeps its reference. Older, or after the log was deleted, its entry may
  /// be gone, and *Details* found nothing — it is recorded anew.
  static String? referenceOf(Object error) {
    if (_tracked(error)) {
      if (_known(error) case final known?
          when clock.now().difference(known.at) < (_sink?.keeps ?? .zero)) {
        return known.reference;
      }
    }
    return AppLog.error(_shown, error);
  }

  static const _shown = 'error shown';

  static void _add(LogEvent event) {
    final sink = _sink;
    if (sink != null && sink.records(event.kind)) sink.add(event);
  }

  /// An [Expando] takes no strings, numbers, booleans or records — what is thrown as
  /// one of those is recorded each time it is reported.
  static bool _tracked(Object error) =>
      error is! String && error is! num && error is! bool && error is! Record;

  static const _referenceLength = 8;
  static const _alphabet = '0123456789abcdef';

  static String _newReference() => .fromCharCodes([
    for (int i = 0; i < _referenceLength; i++)
      _alphabet.codeUnitAt(_random.nextInt(_alphabet.length)),
  ]);
}

/// Events written from more than one place, with their fields: named once, they
/// read the same in the log wherever they come from.
abstract final class LogEvents {
  /// Deleted from its row: written for good once the moment for "Undo" is over.
  static const deleting = 'change.deleting';

  /// "Undo" took a deletion back before it was written.
  static const deletionUndone = 'change.undone';

  static const entity = 'entity';
  static const id = 'id';
}

/// What kind of address a server has, for the app log — never the address itself:
/// `https-lan`, `http-public` and so on. On the home network is what answers on a
/// private or link-local address, `localhost`, or a name without a public domain.
String serverKind(String baseUrl) {
  final uri = Uri.tryParse(baseUrl);
  if (uri == null || uri.host.isEmpty) return _none;
  final host = uri.host.toLowerCase();
  final lan =
      _privateV4.hasMatch(host) ||
      _privateV6.hasMatch(host) ||
      host == _localhost ||
      (!host.contains('.') && !host.contains(':')) ||
      _homeSuffixes.any(host.endsWith);
  return '${uri.scheme}-${lan ? _lan : _public}';
}

const _none = 'none';
const _lan = 'lan';
const _public = 'public';
const _localhost = 'localhost';
const _homeSuffixes = ['.local', '.lan', '.home', '.internal', '.home.arpa'];
final _privateV4 = RegExp(
  r'^(?:10\.|127\.|169\.254\.|192\.168\.|172\.(?:1[6-9]|2\d|3[01])\.)',
);
final _privateV6 = RegExp(r'^(?:::1$|f[cd][0-9a-f]{2}:|fe80:)');
