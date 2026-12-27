import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/common/app_log.dart';
import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/shell/breakpoints.dart';
import '../../../../core/theme/hiwiski_metrics.dart';
import '../../../../core/theme/hiwiski_tokens.dart';
import '../../../../core/ui/hiwiski_page.dart';
import '../../../../core/ui/page_header.dart';
import '../../view/account_danger_dialog.dart';
import '../../view/account_keys.dart';
import '../app_log_view_model.dart';
import 'retention_label.dart';

/// "App log" — what this device records of the app, to find out what went wrong.
///
/// Off until the member switches it on; what it records stays on the device until it
/// is exported, deleted or too old. What it never records is said right at the
/// switch: the content of anything, names, passwords, the server's address.
class AppLogScreen extends ConsumerWidget {
  const AppLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final settings = ref.watch(appLogViewModelProvider).settings;
    final muted = context.texts.bodyMedium?.copyWith(
      color: context.scheme.onSurfaceVariant,
    );
    return HiwiskiPage(
      header: PageHeader(
        title: l.appLogTitle,
        onBack: () => const AccountRoute().go(context),
      ),
      body: ListView(
        padding: Breakpoint.of(context).pagePadding,
        children: [
          Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: HiwiskiMetrics.listMaxWidth,
              ),
              child: Column(
                crossAxisAlignment: .stretch,
                children: [
                  SwitchListTile(
                    key: AccountKeys.appLogRecord,
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.appLogRecord),
                    subtitle: Text(l.appLogRecordHint),
                    value: settings.enabled,
                    onChanged: (enabled) => ref
                        .read(appLogViewModelProvider.notifier)
                        .setEnabled(enabled),
                  ),
                  const SizedBox(height: HiwiskiMetrics.space24),
                  Text(l.appLogReach, style: context.tokens.text.sectionLabel),
                  const SizedBox(height: HiwiskiMetrics.space8),
                  Wrap(
                    spacing: HiwiskiMetrics.space8,
                    runSpacing: HiwiskiMetrics.space8,
                    children: [
                      for (final retention in appLogRetentions)
                        ChoiceChip(
                          label: Text(retentionLabel(l, retention)),
                          selected: settings.retention == retention,
                          onSelected: (_) => ref
                              .read(appLogViewModelProvider.notifier)
                              .setRetention(retention),
                        ),
                    ],
                  ),
                  const SizedBox(height: HiwiskiMetrics.space24),
                  Text(l.appLogKinds, style: context.tokens.text.sectionLabel),
                  for (final kind in LogKind.values)
                    SwitchListTile(
                      key: AccountKeys.appLogKind(kind.name),
                      contentPadding: EdgeInsets.zero,
                      title: Text(kindLabel(l, kind)),
                      subtitle: Text(_kindHint(l, kind), style: muted),
                      value: settings.kinds.contains(kind),
                      onChanged: (recorded) => ref
                          .read(appLogViewModelProvider.notifier)
                          .setKind(kind, recorded),
                    ),
                  const SizedBox(height: HiwiskiMetrics.space24),
                  Wrap(
                    spacing: HiwiskiMetrics.space8,
                    runSpacing: HiwiskiMetrics.space8,
                    children: [
                      FilledButton.tonal(
                        key: AccountKeys.appLogShow,
                        onPressed: () => const AppLogEntriesRoute().go(context),
                        child: Text(l.appLogShow),
                      ),
                      TextButton(
                        key: AccountKeys.appLogDelete,
                        onPressed: () => _confirmClear(context, ref),
                        child: Text(l.appLogDelete),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final l = L.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AccountDangerDialog(
        title: l.appLogDeleteTitle,
        body: l.appLogDeleteBody,
        action: l.actionDelete,
        confirmKey: AccountKeys.appLogDeleteConfirm,
      ),
    );
    if (!(confirmed ?? false)) return;
    await ref.read(appLogViewModelProvider.notifier).clear();
    messenger.showSnackBar(SnackBar(content: Text(l.appLogDeleted)));
  }

  static String _kindHint(L l, LogKind kind) => switch (kind) {
    .error => l.appLogKindErrorHint,
    .warning => l.appLogKindWarningHint,
    .action => l.appLogKindActionHint,
    .sync => l.appLogKindSyncHint,
    .network => l.appLogKindNetworkHint,
    .app => l.appLogKindAppHint,
  };
}

/// A kind of entry, in the member's words — also on each entry in the list.
String kindLabel(L l, LogKind kind) => switch (kind) {
  .error => l.appLogKindError,
  .warning => l.appLogKindWarning,
  .action => l.appLogKindAction,
  .sync => l.appLogKindSync,
  .network => l.appLogKindNetwork,
  .app => l.appLogKindApp,
};
