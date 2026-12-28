import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/common/app_log.dart';
import '../../../../core/common/log_record.dart';
import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/shell/breakpoints.dart';
import '../../../../core/theme/hiwiski_metrics.dart';
import '../../../../core/theme/hiwiski_symbols.dart';
import '../../../../core/theme/hiwiski_tokens.dart';
import '../../../../core/ui/archive_files.dart';
import '../../../../core/ui/hiwiski_page.dart';
import '../../../../core/ui/notice_bar.dart';
import '../../../../core/ui/page_header.dart';
import '../../../../domain/transfer/transfer_bundle.dart';
import '../../app_log/view/app_log_screen.dart';
import '../../view/account_keys.dart';
import '../app_log_entries_view_model.dart';
import '../../../../core/ui/readable_text.dart';

/// The app log's entries, newest first — what an export contains, so that whoever
/// shares it sees what goes out.
///
/// Opened from an error on screen, the entry with its reference is marked.
class AppLogEntriesScreen extends ConsumerWidget {
  const AppLogEntriesScreen({super.key, this.reference});

  final String? reference;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final exporting = ref.watch(appLogExportMutation).isPending;
    final header = PageHeader(
      title: l.appLogEntriesTitle,
      onBack: () => const AppLogRoute().go(context),
      trailing: [
        IconButton(
          tooltip: MaterialLocalizations.of(context)
              .refreshIndicatorSemanticLabel,
          icon: const Icon(HiwiskiSymbols.refresh),
          onPressed: () =>
              ref.read(appLogEntriesViewModelProvider.notifier).refresh(),
        ),
        IconButton(
          key: AccountKeys.appLogExport,
          tooltip: l.appLogExport,
          icon: const Icon(HiwiskiSymbols.download),
          onPressed: exporting ? null : () => _export(ref),
        ),
      ],
    );
    return ref
        .watch(appLogEntriesViewModelProvider)
        .when(
          skipLoadingOnReload: true,
          loading: () => HiwiskiPage.loading(header: header),
          error: (error, _) => HiwiskiPage.error(header: header, error: error),
          data: (state) => HiwiskiPage(
            header: header,
            body: _Entries(state: state, reference: reference),
          ),
        );
  }

  static Future<void> _export(WidgetRef ref) async {
    final ExportedFile file;
    try {
      file = await appLogExportMutation.run(
        ref,
        (tsx) => tsx.get(appLogEntriesViewModelProvider.notifier).export(),
      );
    } on Object {
      // Nothing to show beyond the page: the entries are still there to try again.
      return;
    }
    // Dismissing the save dialog is no error.
    await saveArchive(file.name, file.bytes);
  }
}

class _Entries extends StatelessWidget {
  const _Entries({required this.state, required this.reference});

  final AppLogEntriesState state;
  final String? reference;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final entries = state.entries;
    final muted = context.texts.bodyMedium?.copyWith(
      color: context.scheme.onSurfaceVariant,
    );
    return ListView.builder(
      padding: Breakpoint.of(context).pagePadding,
      itemCount: entries.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const .only(bottom: HiwiskiMetrics.space12),
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                if (!state.recording) ...[
                  NoticeBar.offline(context, text: l.appLogIsOff),
                  const SizedBox(height: HiwiskiMetrics.space8),
                ],
                if (state.trimmedUntil case final until?) ...[
                  NoticeBar.offline(
                    context,
                    text: l.appLogTrimmed(
                      DateFormat.yMd(
                        Localizations.localeOf(context).toLanguageTag(),
                      ).add_Hm().format(until),
                    ),
                  ),
                  const SizedBox(height: HiwiskiMetrics.space8),
                ],
                Text(
                  entries.isEmpty
                      ? l.appLogEmpty
                      : l.appLogCount(entries.length),
                  style: muted,
                ),
              ],
            ),
          );
        }
        final entry = entries[index - 1];
        final marked = reference != null && entry.reference == reference;
        return _Entry(
          key: marked ? AccountKeys.appLogMarked : null,
          entry: entry,
          marked: marked,
        );
      },
    );
  }
}

/// The device's fixed-width font, as for code in a page: the entries are read like
/// the file.
const _monospace = 'monospace';

/// One entry: when, what kind, what happened — and below it everything else it
/// holds, as written.
class _Entry extends StatelessWidget {
  const _Entry({super.key, required this.entry, required this.marked});

  final LogRecord entry;
  final bool marked;

  static const _fieldSeparator = '  ';
  static const _assignment = '=';
  static const _typeSeparator = ': ';

  /// The details of an entry as one block of text: its fields, its reference, its
  /// error with the stack — each value as the file holds it.
  String _details(L l) {
    final lines = <String>[
      if (entry.fields.isNotEmpty)
        [
          for (final MapEntry(:key, :value) in entry.fields.entries)
            '$key$_assignment${value is String ? value : jsonEncode(value)}',
        ].join(_fieldSeparator),
      if (entry.reference case final reference?) l.appLogReference(reference),
      if (entry.error case final error?) ...[
        [
          '${error[LogFormat.errorTypeKey]}',
          if (error[LogFormat.errorMessageKey] case final String message)
            message,
        ].join(_typeSeparator),
        if (error[LogFormat.errorStackKey] case final List<Object?> stack)
          for (final frame in stack) '$frame',
      ],
    ];
    return lines.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final scheme = context.scheme;
    final kind = LogKind.values.asNameMap()[entry.kind];
    final (background, foreground) = switch ((marked, kind)) {
      (true, _) => (scheme.errorContainer, scheme.onErrorContainer),
      (_, LogKind.error) => (null, scheme.error),
      _ => (null, scheme.onSurface),
    };
    final locale = Localizations.localeOf(context).toLanguageTag();
    final time = DateFormat.Md(locale).add_Hms().format(entry.time.toLocal());
    final details = _details(l);
    final code = context.texts.bodySmall?.copyWith(
      fontFamily: _monospace,
      color: marked ? foreground : scheme.onSurfaceVariant,
    );
    return Container(
      color: background,
      padding: const .symmetric(
        vertical: HiwiskiMetrics.space6,
        horizontal: HiwiskiMetrics.space4,
      ),
      child: Column(
        crossAxisAlignment: .start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: time),
                const TextSpan(text: _fieldSeparator),
                TextSpan(
                  text: kind == null ? entry.kind : kindLabel(l, kind),
                  style: TextStyle(color: foreground),
                ),
                if (entry.engine == LogEngine.background.name) ...[
                  const TextSpan(text: _fieldSeparator),
                  TextSpan(text: l.appLogBackground),
                ],
              ],
            ),
            style: context.texts.labelSmall?.copyWith(
              color: marked ? foreground : scheme.onSurfaceVariant,
            ),
          ),
          ReadableText(
            entry.event,
            style: context.texts.bodyMedium?.copyWith(
              fontFamily: _monospace,
              color: foreground,
            ),
          ),
          if (details.isNotEmpty) ReadableText(details, style: code),
        ],
      ),
    );
  }
}
