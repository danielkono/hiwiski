import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../common/app_log.dart';
import '../common/log_record.dart';
import 'log_files.dart';
import 'log_privacy.dart';

/// Writes one engine's app log: the app's, or a background sync's.
///
/// **Buffered, except for errors.** Entries are collected and written every few
/// seconds, so a sync with hundreds of requests does not mean hundreds of file
/// writes; an error is written at once, because the app may not live to write it
/// later. The app also flushes when it goes to the background.
///
/// **Bounded twice.** What is older than the chosen reach is deleted, and the whole
/// log never exceeds [sizeCap]: the oldest segments go first. Both are checked when
/// the log opens, when a new segment begins, when the settings change and before it
/// is read.
class AppLogRecorder implements LogSink {
  AppLogRecorder({
    required this._files,
    required this.engine,
    this._settings = const AppLogSettings(),
    this._header = const {},
  });

  /// Records nothing and keeps nothing: the demo, and wherever no log was opened.
  factory AppLogRecorder.off() => .new(files: MemoryLogFiles(), engine: .app);

  static const sizeCap = 10 * 1024 * 1024;

  /// A segment ends at an eighth of the cap, so the cap drops little at a time.
  static const _segmentCap = sizeCap ~/ 8;
  static const _flushDelay = Duration(seconds: 2);
  static const _maxBuffered = 200;
  static const _shortestStretch = Duration(minutes: 1);
  static const _longestStretch = Duration(hours: 4);

  /// Parsed on the calling isolate below this, where a second one costs more than
  /// it saves.
  static const _parseInPlace = 256 * 1024;

  static const _startEvent = 'app.start';

  final LogFiles _files;
  final LogEngine engine;

  /// Which start of the app an entry belongs to — the same engine starts often.
  final String start = _startId();

  AppLogSettings _settings;
  Map<String, Object?> _header;
  int _seq = 0;
  final _buffer = StringBuffer();
  int _buffered = 0;
  Timer? _timer;

  /// The last write in line; `null` before the first. Not a completed future made
  /// up front: one made where the recorder was built would run every step after it
  /// in that zone, which a test's fake time never reaches.
  Future<void>? _writing;
  String? _segment;
  DateTime? _segmentStart;
  int _segmentSize = 0;

  AppLogSettings get settings => _settings;

  /// Begins this start's log: drops what is too old, and writes the header — what
  /// the app is and runs on — when the log records.
  Future<void> open() async {
    if (_settings.enabled) _addHeader();
    await _queue(_prune);
  }

  /// What the app is and runs on; written at every start and when the log is
  /// switched on.
  set header(Map<String, Object?> fields) => _header = fields;

  /// Switched on, the log begins with a header; switched off, it writes nothing more
  /// and keeps what it has until it is too old or deleted.
  Future<void> apply(AppLogSettings next) async {
    final switchedOn = next.enabled && !_settings.enabled;
    _settings = next;
    if (switchedOn) _addHeader();
    await flush();
    await _queue(_prune);
  }

  @override
  bool records(LogKind kind) => _settings.records(kind);

  @override
  Duration get keeps => _settings.retention;

  @override
  void add(LogEvent event) {
    if (!_settings.records(event.kind)) return;
    _buffer.writeln(_encode(event));
    _buffered++;
    if (event.kind == .error || _buffered >= _maxBuffered) {
      unawaited(flush());
    } else {
      _timer ??= Timer(_flushDelay, () => unawaited(flush()));
    }
  }

  /// The header belongs to no kind: without it no entry can be read.
  void _addHeader() {
    _buffer.writeln(
      _encode(LogEvent(kind: .app, event: _startEvent, fields: _header)),
    );
    _buffered++;
    _timer ??= Timer(_flushDelay, () => unawaited(flush()));
  }

  /// Said in the log itself, of no kind either: on the web a busy hour filled the
  /// cap, and the log reached back far less than the days chosen without a word.
  /// The page says how far it reaches now, and an export where it was cut.
  void _addTrimmed(DateTime until) {
    if (!_settings.enabled) return;
    _buffer.writeln(
      _encode(
        LogEvent(
          kind: .app,
          event: LogFormat.trimmedEvent,
          fields: {LogFormat.trimmedUntilKey: until},
        ),
      ),
    );
    _buffered++;
    _timer ??= Timer(_flushDelay, () => unawaited(flush()));
  }

  String _encode(LogEvent event) => jsonEncode({
    LogFormat.versionKey: LogFormat.version,
    LogFormat.timeKey: clock.now().toUtc().toIso8601String(),
    LogFormat.kindKey: event.kind.name,
    LogFormat.eventKey: event.event,
    LogFormat.engineKey: engine.name,
    LogFormat.startKey: start,
    LogFormat.seqKey: ++_seq,
    if (event.fields.isNotEmpty)
      LogFormat.fieldsKey: {
        for (final MapEntry(:key, :value) in event.fields.entries)
          key: safeValue(value),
      },
    LogFormat.referenceKey: ?event.reference,
    if (event.error case final error?)
      LogFormat.errorKey: describeError(error, event.stack),
  });

  /// Writes what is buffered.
  Future<void> flush() {
    _timer?.cancel();
    _timer = null;
    if (_buffered == 0) return _writing ?? Future.value();
    final text = '$_buffer';
    _buffer.clear();
    _buffered = 0;
    return _queue(() => _write(text));
  }

  /// One write at a time, in order: a prune between two appends would otherwise see
  /// half a segment.
  ///
  /// The line goes on after a step that failed, whose caller alone learns of it:
  /// chained to a failed step, every later write, read and change of the settings
  /// failed with it until the app was started anew.
  Future<void> _queue(AsyncCallback step) {
    final done = _writing?.then((_) => step()) ?? step();
    _writing = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  Future<void> _write(String text) async {
    try {
      final now = clock.now();
      final stretch = _stretchOf(_settings.retention);
      final segment = _segment;
      final begun = _segmentStart;
      final String name;
      if (segment != null &&
          begun != null &&
          now.difference(begun) < stretch &&
          _segmentSize < _segmentCap) {
        name = segment;
      } else {
        name = _segment = '${engine.name}-${now.millisecondsSinceEpoch}';
        _segmentStart = now;
        _segmentSize = 0;
        await _prune();
      }
      await _files.append(name, text);
      _segmentSize += text.length;
    } on Object catch (error) {
      // Not into the log itself: a full disk would only fail again.
      debugPrint('hiwiski: app log not written: ${error.runtimeType}');
    }
  }

  /// A sixth of the reach, so at most a sixth too much is kept before a segment can go.
  static Duration _stretchOf(Duration retention) {
    final sixth = Duration(microseconds: retention.inMicroseconds ~/ 6);
    if (sixth < _shortestStretch) return _shortestStretch;
    return sixth > _longestStretch ? _longestStretch : sixth;
  }

  Future<void> _prune() async {
    try {
      final cutoff = clock.now().subtract(_settings.retention);
      final kept = <LogSegment>[];
      for (final segment in await _files.list()) {
        if (segment.modified.isBefore(cutoff)) {
          await _files.delete(segment.name);
        } else {
          kept.add(segment);
        }
      }
      kept.sort((a, b) => a.modified.compareTo(b.modified));
      int total = kept.fold(0, (sum, segment) => sum + segment.size);
      DateTime? taken;
      for (final segment in kept) {
        if (total <= sizeCap) break;
        if (segment.name == _segment) continue;
        await _files.delete(segment.name);
        total -= segment.size;
        taken = segment.modified;
      }
      if (taken != null) _addTrimmed(taken);
    } on Object catch (error) {
      debugPrint('hiwiski: app log not pruned: ${error.runtimeType}');
    }
  }

  /// Every entry within reach, of both engines, oldest first.
  Future<List<LogRecord>> read() async {
    await flush();
    await _queue(_prune);
    final cutoff = clock.now().subtract(_settings.retention);
    final texts = [
      for (final segment in await _files.list())
        await _files.read(segment.name),
    ];
    final size = texts.fold(0, (sum, text) => sum + text.length);
    final records = size < _parseInPlace
        ? _parse(texts)
        : await compute(_parse, texts);
    return [
      for (final record in records)
        if (!record.time.isBefore(cutoff)) record,
    ]..sort(_byTime);
  }

  /// The size of what is kept, in bytes.
  Future<int> size() async {
    await flush();
    await _writing;
    final segments = await _files.list();
    return segments.fold<int>(0, (sum, segment) => sum + segment.size);
  }

  /// Deletes the whole log, the background sync's part as well. A log that goes on
  /// recording begins again with its header: without it, an export made afterwards
  /// did not say which app and device wrote it.
  Future<void> clear() async {
    _timer?.cancel();
    _timer = null;
    _buffer.clear();
    _buffered = 0;
    // The references errors on screen name lead nowhere now: an error still shown is
    // recorded anew when it is asked for again.
    AppLog.forgetReferences();
    try {
      await _queue(() async {
        try {
          for (final segment in await _files.list()) {
            await _files.delete(segment.name);
          }
        } finally {
          // Begun anew even when a file stayed: the current one may be gone.
          _segment = null;
          _segmentStart = null;
          _segmentSize = 0;
        }
      });
    } finally {
      // Written at once: the member deleted the log to begin clean, and the next
      // entry may be the error they are after.
      if (_settings.enabled) {
        _addHeader();
        await flush();
      }
    }
  }

  static List<LogRecord> _parse(List<String> texts) => [
    for (final text in texts)
      for (final line in const LineSplitter().convert(text))
        ?LogFormat.parse(line),
  ];

  static int _byTime(LogRecord a, LogRecord b) {
    final time = a.time.compareTo(b.time);
    if (time != 0) return time;
    final start = a.start.compareTo(b.start);
    return start != 0 ? start : a.seq.compareTo(b.seq);
  }

  static const _startLength = 6;
  static const _alphabet = '0123456789abcdefghijklmnopqrstuvwxyz';

  static String _startId() {
    final random = Random();
    return String.fromCharCodes([
      for (int i = 0; i < _startLength; i++)
        _alphabet.codeUnitAt(random.nextInt(_alphabet.length)),
    ]);
  }
}
