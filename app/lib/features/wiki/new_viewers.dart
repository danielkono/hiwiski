import '../../data/access/access_repository.dart';
import '../../data/family/family_repository.dart';
import '../../domain/access/access_rules.dart';
import '../../domain/common/item_ref.dart';
import '../../domain/wiki/page_moves.dart';
import '../../domain/wiki/wiki_page.dart';

/// Who moving [page] under [parent] shows it to that does not see it now — `null`
/// when nobody: at the root, where a page inherits nothing and can only be seen by
/// fewer, and without a member signed in, on the device alone, where nobody else
/// sees anything. Asked before the move, from the page and from the tree alike.
Future<NewViewers?> newViewersOfMove({
  required AccessRepository access,
  required FamilyRepository family,
  required WikiPage page,
  required WikiPage? parent,
  required String? me,
}) async {
  if (me == null || parent == null || parent.id == page.parentId) return null;
  final gained = gainedByMove(
    page: await access.currentSheet(ItemRef.wikiPage(page.id)),
    parent: await access.currentSheet(ItemRef.wikiPage(parent.id)),
    me: me,
  );
  if (gained == null) return NewViewers(under: parent.title, names: null);
  if (gained.isEmpty) return null;
  return NewViewers(
    under: parent.title,
    names: namesOf(
      gained,
      members: {
        for (final member in await family.watchMembers().first)
          member.id: member.displayName,
      },
      groups: {
        for (final group in await family.watchGroups().first)
          group.id: group.name,
      },
    ),
  );
}
