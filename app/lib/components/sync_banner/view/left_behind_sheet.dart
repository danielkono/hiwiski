import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/common/wire.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/hiwiski_metrics.dart';
import '../../../core/theme/hiwiski_symbols.dart';
import '../../../core/theme/hiwiski_tokens.dart';
import '../../../core/ui/hiwiski_sheet.dart';
import '../../../core/ui/loading_strip.dart';
import '../../../core/ui/notice_bar.dart';
import '../../../core/ui/sync_item_label.dart';
import '../sync_banner_view_model.dart';

/// **What a backup restore left behind on this device**.
///
/// The server was restored to an older state, and this device had seen more: a task
/// created since, a list renamed since. Brought back, it goes to the server like any
/// change made here — after a lost server, that is the week between the backup and
/// the loss, from the phones.
Future<void> showLeftBehindSheet(BuildContext context) =>
    showHiwiskiSheet<void>(
      context: context,
      title: L.of(context).leftBehindTitle,
      builder: (context) => const _LeftBehindBody(),
    );

class _LeftBehindBody extends ConsumerWidget {
  const _LeftBehindBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(leftBehindViewModelProvider)
      .when(
        skipLoadingOnReload: true,
        loading: () => const LoadingStrip(loading: true),
        error: (error, _) => NoticeBar.failure(context, error: error),
        data: (entries) => _LeftBehindList(entries: entries),
      );
}

class _LeftBehindList extends ConsumerStatefulWidget {
  const _LeftBehindList({required this.entries});

  final List<LeftBehindEntry> entries;

  @override
  ConsumerState<_LeftBehindList> createState() => _LeftBehindListState();
}

class _LeftBehindListState extends ConsumerState<_LeftBehindList> {
  /// From this many on, the list gets a search: after a restore it held nearly two
  /// hundred, and one entry could only be found by scrolling.
  static const _searchFrom = 9;

  String _query = '';

  bool _matches(L l, LeftBehindEntry entry) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;
    return [
      syncItemLabel(l, entry.item.entityType, entry.item.label),
      entry.item.place ?? '',
      entry.owner,
    ].any((text) => text.toLowerCase().contains(query));
  }

  Future<void> _restoreAll() async {
    await ref.read(leftBehindViewModelProvider.notifier).restore();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _discardAll() async {
    final l = L.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.leftBehindDiscardConfirm),
        content: Text(l.leftBehindDiscardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.leftBehindDiscardAll),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false) || !mounted) return;
    await ref.read(leftBehindViewModelProvider.notifier).discard();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final entries = widget.entries;
    if (entries.isEmpty) {
      return Padding(
        padding: const .symmetric(vertical: HiwiskiMetrics.space20),
        child: Text(l.leftBehindEmpty, style: context.texts.bodyMedium),
      );
    }
    final shown = [
      for (final entry in entries)
        if (_matches(l, entry)) entry,
    ];
    final mine = [
      for (final entry in shown)
        if (entry.mine) entry,
    ];
    final others = [
      for (final entry in shown)
        if (!entry.mine) entry,
    ];
    // Headed only when both are there: a list of the member's own needs no "yours".
    final headed = mine.isNotEmpty && others.isNotEmpty;
    final heading = context.texts.titleSmall;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Text(
          l.leftBehindIntro,
          style: context.texts.bodySmall?.copyWith(
            color: context.scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: HiwiskiMetrics.space16),
        if (entries.length >= _searchFrom) ...[
          TextField(
            decoration: InputDecoration(
              hintText: l.leftBehindSearch,
              prefixIcon: const Icon(HiwiskiSymbols.search),
              isDense: true,
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: HiwiskiMetrics.space8),
        ],
        if (shown.isEmpty)
          Padding(
            padding: const .symmetric(vertical: HiwiskiMetrics.space20),
            child: Text(l.leftBehindNoMatch, style: context.texts.bodyMedium),
          ),
        if (headed) Text(l.leftBehindMine, style: heading),
        for (final entry in mine)
          _LeftBehindRow(
            key: ValueKey((entry.item.entityType, entry.item.entityId)),
            entry: entry,
          ),
        if (headed) ...[
          const SizedBox(height: HiwiskiMetrics.space12),
          Text(l.leftBehindOthers, style: heading),
          Text(
            l.leftBehindOthersHint,
            style: context.texts.bodySmall?.copyWith(
              color: context.scheme.onSurfaceVariant,
            ),
          ),
        ],
        for (final entry in others)
          _LeftBehindRow(
            key: ValueKey((entry.item.entityType, entry.item.entityId)),
            entry: entry,
          ),
        SheetActions(
          children: [
            TextButton(
              onPressed: () => unawaited(_discardAll()),
              style: TextButton.styleFrom(
                foregroundColor: context.scheme.error,
              ),
              child: Text(l.leftBehindDiscardAll),
            ),
            FilledButton(
              onPressed: () => unawaited(_restoreAll()),
              child: Text(l.leftBehindRestoreAll),
            ),
          ],
        ),
      ],
    );
  }
}

/// One entry: its name, and below it what it is, where it lies and whose it is.
class _LeftBehindRow extends ConsumerWidget {
  const _LeftBehindRow({super.key, required this.entry});

  final LeftBehindEntry entry;

  static IconData _icon(String type) => switch (type) {
    EntityTypes.todoList => HiwiskiSymbols.checklist,
    EntityTypes.todo => HiwiskiSymbols.taskAlt,
    EntityTypes.calendar => HiwiskiSymbols.calendarMonth,
    EntityTypes.event => HiwiskiSymbols.event,
    EntityTypes.calendarSubscription ||
    EntityTypes.calendarFeed => HiwiskiSymbols.rssFeed,
    EntityTypes.wikiPage => HiwiskiSymbols.description,
    EntityTypes.tag => HiwiskiSymbols.sell,
    EntityTypes.board || EntityTypes.widget => HiwiskiSymbols.dashboard,
    EntityTypes.pinboardNode || EntityTypes.pinboardEdge => HiwiskiSymbols.hub,
    _ => HiwiskiSymbols.backup,
  };

  /// The kind of item in words, where the icon alone may not say it.
  static String? _kind(L l, String type) => switch (type) {
    EntityTypes.todo => l.linkTypeTodo,
    EntityTypes.todoList => l.linkTypeTodoList,
    EntityTypes.event => l.linkTypeEvent,
    EntityTypes.calendar => l.navCalendar,
    EntityTypes.wikiPage => l.linkTypeWikiPage,
    _ => null,
  };

  /// What it is, where it lies and whose it is — the name alone did not tell a
  /// recipe's subpage from a task, or the member's own from another's.
  static String _about(L l, LeftBehindEntry entry) => [
    ?_kind(l, entry.item.entityType),
    if (entry.item.place case final place?) l.leftBehindPlace(place),
    if (!entry.mine && entry.owner.isNotEmpty) l.leftBehindOwner(entry.owner),
  ].join(' · ');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final about = _about(l, entry);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(_icon(entry.item.entityType)),
      title: Text(syncItemLabel(l, entry.item.entityType, entry.item.label)),
      subtitle: about.isEmpty && !entry.item.deleted
          ? null
          : Text(
              [
                if (about.isNotEmpty) about,
                if (entry.item.deleted) l.leftBehindDeleted,
              ].join('\n'),
              style: context.texts.bodySmall,
            ),
      trailing: TextButton(
        onPressed: () => unawaited(
          ref.read(leftBehindViewModelProvider.notifier).restore(entry.item),
        ),
        child: Text(l.leftBehindRestoreOne),
      ),
    );
  }
}
