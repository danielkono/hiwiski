import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'log_files.dart';

/// The log's folder in the app's support directory — beside the database, out of the
/// member's documents, reachable from the background sync as well.
Future<LogFiles> openLogFiles() async {
  final base = await getApplicationSupportDirectory();
  return DirectoryLogFiles(
    Directory('${base.path}${Platform.pathSeparator}$_folder'),
  );
}

const _folder = 'app-log';
const _extension = '.jsonl';

class DirectoryLogFiles implements LogFiles {
  DirectoryLogFiles(this._directory);

  final Directory _directory;

  File _file(String segment) =>
      .new('${_directory.path}${Platform.pathSeparator}$segment$_extension');

  @override
  Future<List<LogSegment>> list() async {
    if (!await _directory.exists()) return const [];
    final segments = <LogSegment>[];
    await for (final entry in _directory.list()) {
      if (entry is! File || !entry.path.endsWith(_extension)) continue;
      final name = entry.uri.pathSegments.last;
      final stat = await entry.stat();
      // Deleted by the other engine between listing and reading.
      if (stat.type == .notFound) continue;
      segments.add((
        name: name.substring(0, name.length - _extension.length),
        modified: stat.modified,
        size: stat.size,
      ));
    }
    return segments;
  }

  @override
  Future<void> append(String segment, String text) async {
    await _directory.create(recursive: true);
    await _file(segment).writeAsString(text, mode: .append, flush: true);
  }

  @override
  Future<String> read(String segment) async {
    try {
      // A line the app was ending in the middle of may stop inside a character.
      return utf8.decode(
        await _file(segment).readAsBytes(),
        allowMalformed: true,
      );
    } on FileSystemException {
      return '';
    }
  }

  @override
  Future<void> delete(String segment) async {
    final file = _file(segment);
    // Already gone where the other engine pruned it too.
    if (await file.exists()) await file.delete();
  }
}
