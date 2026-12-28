import 'dart:convert';

import 'package:meta/meta.dart';

/// One line of the app log as it was written, read back to be shown.
///
/// The file is JSON Lines, one object per entry (`docs/development/app.md`, "The app
/// log"): `v` the format, `time` in UTC, `kind`, `event`, `engine`, `start` (which
/// start of the app wrote it), `seq` (its order within that start), and where they
/// apply `fields`, `ref` and `error`.
@immutable
class const LogRecord({
  required final DateTime time,
  required final String kind,
  required final String event,
  required final String engine,
  required final String start,
  required final int seq,
  final Map<String, Object?> fields = const {},
  final String? reference,

  /// The error's type, its message without content, and its stack.
  final Map<String, Object?>? error,

  /// The line exactly as written — what an export contains.
  required final String line,
});

/// The format of an app log line: its keys, and how a line is read back.
abstract final class LogFormat {
  static const version = 1;

  static const versionKey = 'v';
  static const timeKey = 'time';
  static const kindKey = 'kind';
  static const eventKey = 'event';
  static const engineKey = 'engine';
  static const startKey = 'start';
  static const seqKey = 'seq';
  static const fieldsKey = 'fields';
  static const referenceKey = 'ref';
  static const errorKey = 'error';

  /// Written when the size cap took the oldest entries, before their reach was
  /// up; [trimmedUntilKey] is the time of the newest entry taken.
  static const trimmedEvent = 'log.trimmed';
  static const trimmedUntilKey = 'until';

  /// The keys of an [error].
  static const errorTypeKey = 'type';
  static const errorMessageKey = 'message';
  static const errorStackKey = 'stack';

  /// A line read back; `null` for one cut off — the app ended in the middle of
  /// writing it — or written by a format this app does not know.
  static LogRecord? parse(String line) {
    final Object? decoded;
    try {
      decoded = jsonDecode(line);
    } on FormatException {
      return null;
    }
    if (decoded case {
      versionKey: version,
      timeKey: final String time,
      kindKey: final String kind,
      eventKey: final String event,
      engineKey: final String engine,
      startKey: final String start,
      seqKey: final int seq,
    }) {
      final at = DateTime.tryParse(time);
      if (at == null) return null;
      return LogRecord(
        time: at,
        kind: kind,
        event: event,
        engine: engine,
        start: start,
        seq: seq,
        fields: switch (decoded[fieldsKey]) {
          final Map<String, Object?> fields => fields,
          _ => const {},
        },
        reference: decoded[referenceKey] as String?,
        error: switch (decoded[errorKey]) {
          final Map<String, Object?> error => error,
          _ => null,
        },
        line: line,
      );
    }
    return null;
  }
}
