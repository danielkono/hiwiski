import '../../core/api/generated/export.dart';
import '../../core/common/wire.dart';

/// Changing the item: title, text, tags, deleting — *write* only.
bool mayWrite(AccessLevel? level) => level == null || level == .write;

/// Whether *check off* means anything on this type — only where something can be
/// ticked: lists and their tasks. On a calendar or a page the level would be *read*
/// under another name.
bool checkApplies(String itemType) =>
    itemType == EntityTypes.todoList || itemType == EntityTypes.todo;

/// Whether [me] owns the item [ownerId] names — `true` while nobody is known yet.
///
/// Deleting or moving a container (a list, a calendar, a shared page) and changing a
/// list's assignees are its owner's: that changes who sees what, which *write* does
/// not allow. The server refuses them for everyone else; offered
/// anyway, the change vanished and came back with an error.
bool ownsItem(String ownerId, String? me) => me == null || ownerId == me;

/// Toggling a task's done state — *check off* and *write*.
bool mayCheck(AccessLevel? level) => level != .read;

/// Of [items], those [me] may put something new into — their own first, then those
/// shared with them to write, each group in its order. One shared to read or check
/// off only was offered, even preselected as the first, and refused what went into
/// it afterwards: an event into the family calendar, a recipe's ingredients onto a
/// list to tick off. A level not known — offline, a share sheet never seen — hides
/// nothing, as everywhere else.
List<T> writableFirst<T>(
  Iterable<T> items, {
  required String Function(T item) ownerOf,
  required AccessLevel? Function(T item) levelOf,
  required String? me,
}) => [
  for (final item in items)
    if (ownsItem(ownerOf(item), me)) item,
  for (final item in items)
    if (!ownsItem(ownerOf(item), me) && mayWrite(levelOf(item))) item,
];

/// Who sees an item besides its owner, at a glance.
enum ShareReach {
  /// Its owner alone: a lock.
  private,

  /// Single people — the member looking may be one of them.
  people,

  /// A group.
  group,
}

/// Who sees an item besides its owner, from its share sheet. A page shared with
/// single people showed the lock of a private one: to whoever it was shared with,
/// it looked like their own private page.
ShareReach reachOf(ShareSheet sheet) {
  final others = sheet.entries.where((entry) => entry.source != .owner);
  if (others.any((entry) => entry.subjectType == .group)) return .group;
  return others.isEmpty ? .private : .people;
}

/// Who would come to see a page moved under a new parent, by the sheets of both —
/// `null` when that cannot be told.
///
/// A page with a share of its own keeps it and inherits nothing: moved, it is seen as
/// before. One without takes on its new parent's: whoever sees the parent — its owner
/// included — sees the page then too. A private diary moved under the family's page
/// was shown to the family without a word.
///
/// Without the page's sheet — offline, or still being created here — only a parent
/// that nobody but [me] sees tells for sure that nobody gains.
List<ShareEntry>? gainedByMove({
  required ShareSheet? page,
  required ShareSheet? parent,
  required String? me,
}) {
  if (page != null && page.entries.any((entry) => entry.source == .direct)) {
    return const [];
  }
  if (parent == null) return null;
  final others = [
    for (final entry in parent.entries)
      if (!(entry.subjectType == .member && entry.subjectId == me)) entry,
  ];
  if (page == null) return others.isEmpty ? const [] : null;
  bool seen(ShareEntry entry) => page.entries.any(
    (now) =>
        now.subjectType == entry.subjectType &&
        now.subjectId == entry.subjectId,
  );
  return [
    for (final entry in others)
      if (!seen(entry)) entry,
  ];
}

/// The names of [entries] — `null` when one of them has none here: better a question
/// without names than one that leaves someone out.
List<String>? namesOf(
  List<ShareEntry> entries, {
  required Map<String, String> members,
  required Map<String, String> groups,
}) {
  final names = [
    for (final entry in entries)
      ?switch (entry.subjectType) {
        .group => groups[entry.subjectId],
        _ => members[entry.subjectId],
      },
  ];
  return names.length == entries.length ? names : null;
}
