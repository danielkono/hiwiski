import 'package:hiwiski/core/common/app_log.dart';

/// The app log's entries as they come, kept in memory instead of written anywhere.
final class CollectedLog implements LogSink {
  final events = <LogEvent>[];

  /// Whether it takes entries at all: off, as when the member has not switched the
  /// log on.
  bool recording = true;

  @override
  bool records(LogKind kind) => recording;

  @override
  void add(LogEvent event) => events.add(event);

  @override
  Duration keeps = const Duration(hours: 1);
}
