import 'log_files.dart';

/// In the browser the log stays in memory: it goes with the tab, like the database.
Future<LogFiles> openLogFiles() async => MemoryLogFiles();
