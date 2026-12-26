import 'package:clock/clock.dart';

export 'log_files_stub.dart' if (dart.library.io) 'log_files_io.dart';

/// One file of the app log: what one engine wrote during one stretch of time.
typedef LogSegment = ({String name, DateTime modified, int size});

/// Where the app log's lines are kept: segment files of JSON Lines, so that what is
/// older than the log reaches is dropped a whole file at a time, without rewriting
/// anything. Each engine writes its own segments; the app and a background sync never
/// append to the same file.
abstract interface class LogFiles {
  Future<List<LogSegment>> list();

  /// Appends [text] — whole lines — to [segment], creating it.
  Future<void> append(String segment, String text);

  Future<String> read(String segment);

  Future<void> delete(String segment);
}

/// The log in memory only: in the browser, where nothing of the family stays on the
/// device and the log goes with the tab, and in tests.
class MemoryLogFiles implements LogFiles {
  final _segments = <String, ({StringBuffer text, DateTime modified})>{};

  @override
  Future<List<LogSegment>> list() async => [
    for (final MapEntry(:key, :value) in _segments.entries)
      (name: key, modified: value.modified, size: value.text.length),
  ];

  @override
  Future<void> append(String segment, String text) async {
    final current = _segments[segment]?.text ?? StringBuffer();
    _segments[segment] = (text: current..write(text), modified: clock.now());
  }

  @override
  Future<String> read(String segment) async => '${_segments[segment]?.text}';

  @override
  Future<void> delete(String segment) async => _segments.remove(segment);
}
