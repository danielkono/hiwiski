import 'package:drift/drift.dart';

import '../api/generated/export.dart';
import '../db/hiwiski_database.dart';
import 'entity_codec.dart';

/// Puts [items] in place of what a kiosk's tiles showed before — and [members], whom a
/// pinboard's member elements and the tasks' assignees name.
///
/// Only for a database that is nothing but a copy of the server's answer — the
/// kiosk's, in memory, beside the device's own. Nothing in it was changed on this
/// device, so nothing goes into an outbox; the device's own changes go through
/// `LocalWrites`. A tick the kiosk made and has not sent yet goes with it: the server's
/// state is what the board shows.
Future<void> replaceTiles(
  HiwiskiDatabase tiles,
  List<ChangeEnvelope> items, {
  List<Member> members = const [],
}) => tiles.transaction(() async {
  // Content before its containers: a connection goes before its elements, an element
  // before its page.
  for (final TableInfo<Table, Object?> table in [
    tiles.pinboardEdges,
    tiles.pinboardNodes,
    tiles.events,
    tiles.calendars,
    tiles.todos,
    tiles.todoLists,
    tiles.wikiPages,
    tiles.members,
    tiles.outboxEntries,
  ]) {
    await tiles.delete(table).go();
  }
  for (final item in items) {
    final codec = entityCodecs
        .where((candidate) => candidate.entityType == item.entityType)
        .firstOrNull;
    if (codec == null) continue;
    await codec.upsert(
      tiles,
      id: item.entityId,
      ownerId: item.ownerId ?? '',
      version: item.version,
      containerId: item.containerId,
      entityKey: item.entityKey,
      fields: item.fields ?? const {},
    );
  }
  for (final member in members) {
    await tiles
        .into(tiles.members)
        .insert(
          MembersCompanion.insert(
            id: member.id,
            username: member.username,
            displayName: member.displayName,
            colorToken: Value(member.colorToken.toJson()),
            isAdmin: Value(member.isAdmin),
            avatarImageId: Value(member.avatarImageId),
          ),
        );
  }
});
