import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../app/link_index.dart';
import '../../app/repositories.dart';
import '../../app/stores.dart';
import '../../core/api/generated/export.dart' show Member;
import '../../core/common/build_flavor.dart';
import '../../core/common/wire.dart';
import '../../core/sync/sync_status.dart';
import '../../domain/common/release_version.dart';
import '../../domain/links/link_index.dart';
import '../../domain/sync/sync_items.dart';
import '../../domain/todo/kanban.dart';
import '../../domain/todo/todo_items.dart';
import '../../domain/wiki/pinboard.dart';

part 'sync_banner_view_model.g.dart';

/// What the banner above every page says: offline, stuck changes, conflicts, a newer
/// web app, an app or a server behind the other.
@immutable
class const SyncBannerState({
  required final SyncStatus status,
  required final List<SyncConflict> conflicts,

  /// The server serves another web app than the one running in this tab.
  required final bool webUpdate,

  /// What a conflict's item is called — "Title was changed" alone does not say which
  /// of twelve tasks.
  required final LinkIndex index,

  /// For a card's conflict over its column: the board's columns by conflict id, so
  /// the sheet names the column instead of showing its id.
  required final Map<String, List<KanbanColumn>> boards,

  /// For a conflict on a pinboard's element or connection: its page by conflict id,
  /// so the sheet can show it there — an element has no page of its own.
  final Map<String, String> pinboards = const {},

  /// The conflicts decided together with one in [conflicts], by its id: an element's
  /// x and y lost against the same move and are one conflict to the person, its width
  /// and height too.
  final Map<String, List<SyncConflict>> partners = const {},

  /// The family's names by member id — for a conflict over whom a pinboard's member
  /// element shows: its address names a member, whom the link index does not know.
  final Map<String, String> members = const {},

  /// The public demo: every page says that nothing is kept — until the member closes
  /// it for this page load.
  final bool demo = false,

  /// Offline, and the notice not closed for this time offline.
  final bool offline = false,

  /// The server's version where it is older than this app and its notice was not
  /// closed for that version; [appVersion] says what the app is.
  final String? olderServer,
  final String appVersion = '',

  /// The version the server needs at least, where this app is older — not to be
  /// closed: the app has to be updated.
  final String? requiredApp,

  /// What a backup restore left behind on this device, waiting to be brought back.
  final int leftBehind = 0,
});

@riverpod
Stream<List<SyncConflict>> _conflicts(Ref ref) =>
    ref.watch(syncRepositoryProvider).watchConflicts();

@riverpod
Stream<TodoList?> _list(Ref ref, String listId) =>
    ref.watch(todoRepositoryProvider).watchList(listId);

@riverpod
Stream<List<OutboxChange>> _stuck(Ref ref) =>
    ref.watch(syncRepositoryProvider).watchStuck();

@riverpod
Stream<List<Member>> _members(Ref ref) =>
    ref.watch(familyRepositoryProvider).watchMembers();

@riverpod
Stream<List<LeftBehindItem>> _leftBehind(Ref ref) =>
    ref.watch(syncRepositoryProvider).watchLeftBehind();

@riverpod
Future<({String version, String build})> _appVersion(Ref ref) =>
    ref.watch(appInfoRepositoryProvider).version();

@riverpod
class SyncBannerViewModel extends _$SyncBannerViewModel {
  @override
  Future<SyncBannerState> build() async {
    final status = ref.watch(syncStatusProvider);
    final webUpdate = ref.watch(webUpdateProvider);
    final index = ref.watch(linkIndexProvider);
    final todos = ref.read(todoRepositoryProvider);
    // Decorates the banner: not waited for.
    final leftBehind = ref.watch(_leftBehindProvider).value?.length ?? 0;
    final dismissed = ref.watch(noticesProvider);
    final handshake = ref.watch(sessionProvider.select((s) => s.handshake));
    final appVersion = ref.watch(_appVersionProvider).value?.version ?? '';
    final olderServer = olderServerVersion(
      app: appVersion,
      server: handshake?.serverVersion,
    );
    final groups = groupConflicts(await ref.watch(_conflictsProvider.future));
    final conflicts = [for (final group in groups) group.first];
    final boards = <String, List<KanbanColumn>>{};
    for (final conflict in conflicts) {
      if (conflict.entityType != EntityTypes.todo ||
          conflict.field != WireFields.columnId) {
        continue;
      }
      final listId = await todos.listOf(conflict.entityId);
      if (listId == null) continue;
      final list = await ref.watch(_listProvider(listId).future);
      boards[conflict.id] = parseColumns(list?.columns);
    }
    final maps = ref.read(pinboardRepositoryProvider);
    final pinboards = <String, String>{};
    for (final conflict in conflicts) {
      if (conflict.entityType != EntityTypes.pinboardNode &&
          conflict.entityType != EntityTypes.pinboardEdge) {
        continue;
      }
      final pageId = await maps.pageOf(conflict.entityType, conflict.entityId);
      if (pageId != null) pinboards[conflict.id] = pageId;
    }
    // Only for a conflict over an element's target — the banner stands on every
    // page — and not waited for: the names come from the server, and offline they
    // may never come.
    final aboutTargets = conflicts.any(
      (conflict) =>
          conflict.entityType == EntityTypes.pinboardNode &&
          conflict.field == WireFields.target,
    );
    final members = aboutTargets
        ? {
            for (final member
                in ref.watch(_membersProvider).value ?? const <Member>[])
              member.id: member.displayName,
          }
        : const <String, String>{};
    return SyncBannerState(
      demo: BuildFlavor.demo && !dismissed.demo,
      offline: !status.online && !dismissed.offline,
      olderServer: olderServer == dismissed.olderServer ? null : olderServer,
      appVersion: appVersion,
      requiredApp: requiredAppVersion(
        app: appVersion,
        minimum: handshake?.minClientVersion,
      ),
      status: status,
      conflicts: conflicts,
      webUpdate: webUpdate,
      index: index,
      boards: boards,
      pinboards: pinboards,
      partners: {
        for (final group in groups)
          if (group.length > 1) group.first.id: group.sublist(1),
      },
      members: members,
      leftBehind: leftBehind,
    );
  }

  void reload() => ref.read(webUpdateStoreProvider).reload();

  /// Closes the offline notice until the device has been online again.
  Future<void> dismissOffline() =>
      ref.read(noticeStoreProvider).dismissOffline();

  /// Closes the notice of an older server for its version.
  Future<void> dismissOlderServer() async {
    final server = state.value?.olderServer;
    if (server != null) {
      await ref.read(noticeStoreProvider).dismissOlderServer(server);
    }
  }

  /// Closes the demo's notice for this page load.
  void dismissDemo() => ref.read(noticeStoreProvider).dismissDemo();

  /// "Apply anyway": the device's own discarded version goes out once more — with
  /// what is decided together with it.
  Future<void> takeMine(SyncConflict conflict) async {
    final sync = ref.read(syncRepositoryProvider);
    for (final each in _together(conflict)) {
      await sync.takeMine(each);
    }
  }

  /// Seen, and the server state accepted.
  Future<void> dismissConflict(SyncConflict conflict) async {
    final sync = ref.read(syncRepositoryProvider);
    for (final each in _together(conflict)) {
      await sync.dismissConflict(each);
    }
  }

  List<SyncConflict> _together(SyncConflict conflict) => [
    conflict,
    ...?state.value?.partners[conflict.id],
  ];
}

/// The stuck changes, as a list that closes as soon as nothing is stuck any more.
@riverpod
class StuckChangesViewModel extends _$StuckChangesViewModel {
  @override
  Future<List<OutboxChange>> build() => ref.watch(_stuckProvider.future);

  /// Tries every stuck change once more.
  Future<void> retry() => ref.read(syncRepositoryProvider).retryStuck();

  /// Gives the stuck changes up.
  Future<void> discard() => ref.read(syncRepositoryProvider).discardStuck();
}

/// One entry of what a backup restore left behind, as the list shows it.
@immutable
class const LeftBehindEntry({
  required final LeftBehindItem item,

  /// The member's own. The others' are listed after them: nearly two hundred bare
  /// names mixed the member's few with what others had changed.
  required final bool mine,

  /// The owner's name, for an entry not the member's own; empty if unknown.
  required final String owner,
}) {
  @override
  bool operator ==(Object other) =>
      other is LeftBehindEntry &&
      other.item == item &&
      other.mine == mine &&
      other.owner == owner;

  @override
  int get hashCode => Object.hash(item, mine, owner);
}

/// What a backup restore left behind, as a list that closes once it is decided.
@riverpod
class LeftBehindViewModel extends _$LeftBehindViewModel {
  @override
  Future<List<LeftBehindEntry>> build() async {
    final items = await ref.watch(_leftBehindProvider.future);
    final me = ref.watch(sessionProvider.select((s) => s.member?.id));
    final names = {
      for (final member
          in ref.watch(_membersProvider).value ?? const <Member>[])
        member.id: member.displayName,
    };
    final entries = [
      for (final item in items)
        LeftBehindEntry(
          item: item,
          mine: item.ownerId == me,
          owner: names[item.ownerId] ?? '',
        ),
    ];
    return [
      ...entries.where((entry) => entry.mine),
      ...entries.where((entry) => !entry.mine),
    ];
  }

  /// Brings [item] back — every one without.
  Future<void> restore([LeftBehindItem? item]) => ref
      .read(syncRepositoryProvider)
      .restoreLeftBehind(item == null ? null : [item]);

  /// Lets [item] go — every one without.
  Future<void> discard([LeftBehindItem? item]) => ref
      .read(syncRepositoryProvider)
      .discardLeftBehind(item == null ? null : [item]);
}
