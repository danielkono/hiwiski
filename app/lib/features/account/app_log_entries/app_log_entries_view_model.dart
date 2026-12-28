import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:meta/meta.dart';
import 'package:riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../app/stores.dart';
import '../../../core/common/command.dart';
import '../../../core/common/log_record.dart';
import '../../../domain/transfer/transfer_bundle.dart';

part 'app_log_entries_view_model.g.dart';

/// `export`, run by the screen: it saves the file the command answers with.
final appLogExportMutation = Mutation<ExportedFile>(
  label: 'appLogEntriesViewModel.export',
);

/// The app log's entries as they were written — what an export contains, nothing
/// more and nothing less.
@immutable
class const AppLogEntriesState({
  /// Newest first: what is looked for has usually just happened.
  required final List<LogRecord> entries,

  /// Whether the log records now; off, the list ends where it was switched off.
  required final bool recording,

  /// Up to when the size cap took the oldest entries, the last time it did;
  /// `null` while it never had to.
  final DateTime? trimmedUntil,
});

@riverpod
Future<List<LogRecord>> _entries(Ref ref) =>
    ref.watch(appLogStoreProvider).entries();

@riverpod
class AppLogEntriesViewModel extends _$AppLogEntriesViewModel {
  @override
  Future<AppLogEntriesState> build() async {
    final recording = ref.watch(
      appLogSettingsProvider.select((settings) => settings.enabled),
    );
    final entries = await ref.watch(_entriesProvider.future);
    return AppLogEntriesState(
      entries: entries.reversed.toList(),
      recording: recording,
      trimmedUntil: entries
          .where((entry) => entry.event == LogFormat.trimmedEvent)
          .map(
            (entry) => switch (entry.fields[LogFormat.trimmedUntilKey]) {
              final String until => DateTime.tryParse(until)?.toLocal(),
              _ => null,
            },
          )
          .nonNulls
          .lastOrNull,
    );
  }

  /// Reads the log again: entries keep coming while the page is open.
  Future<void> refresh() async => ref.invalidate(_entriesProvider);

  /// The entries shown, oldest first, as JSON Lines — exactly the lines the page
  /// lists.
  @command
  Future<ExportedFile> export() async {
    final shown = state.value?.entries ?? const <LogRecord>[];
    final text = StringBuffer();
    for (final entry in shown.reversed) {
      text.writeln(entry.line);
    }
    final stamp = DateFormat(_stampPattern).format(clock.now());
    return ExportedFile('$_namePrefix$stamp$_extension', utf8.encode('$text'));
  }

  static const _namePrefix = 'hiwiski-app-log-';
  static const _stampPattern = 'yyyyMMdd-HHmm';
  static const _extension = '.jsonl';
}
