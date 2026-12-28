import 'dart:convert';

import '../../core/common/wire.dart';

// The domain models of this feature, field for field what the local database
// stores. The repository maps its rows onto them: the layers above see these
// classes, never a Drift row.

/// A field where the server kept a different value than this device sent.
class SyncConflict {
  const SyncConflict({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.field,
    this.mine,
    this.theirs,
    this.base,
    required this.detectedAt,
  });

  final String id;
  final String entityType;
  final String entityId;
  final String field;
  final String? mine;
  final String? theirs;
  final String? base;
  final DateTime detectedAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SyncConflict &&
          other.id == id &&
          other.entityType == entityType &&
          other.entityId == entityId &&
          other.field == field &&
          other.mine == mine &&
          other.theirs == theirs &&
          other.base == base &&
          other.detectedAt == detectedAt;

  @override
  int get hashCode => Object.hashAll([
    id,
    entityType,
    entityId,
    field,
    mine,
    theirs,
    base,
    detectedAt,
  ]);
}

/// A change waiting in the outbox — or stuck there.
class OutboxChange {
  const OutboxChange({
    required this.mutationId,
    required this.entityType,
    required this.entityId,
    this.containerType,
    this.containerId,
    required this.op,
    required this.fields,
    this.baseVersion,
    this.dependsOn,
    required this.state,
    this.errorCode,
    required this.attempts,
    required this.createdAt,
    this.label,
  });

  final String mutationId;
  final String entityType;
  final String entityId;
  final String? containerType;
  final String? containerId;
  final String op;
  final String fields;
  final int? baseVersion;
  final String? dependsOn;
  final String state;
  final String? errorCode;
  final int attempts;
  final DateTime createdAt;
  final String? label;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OutboxChange &&
          other.mutationId == mutationId &&
          other.entityType == entityType &&
          other.entityId == entityId &&
          other.containerType == containerType &&
          other.containerId == containerId &&
          other.op == op &&
          other.fields == fields &&
          other.baseVersion == baseVersion &&
          other.dependsOn == dependsOn &&
          other.state == state &&
          other.errorCode == errorCode &&
          other.attempts == attempts &&
          other.createdAt == createdAt &&
          other.label == label;

  @override
  int get hashCode => Object.hashAll([
    mutationId,
    entityType,
    entityId,
    containerType,
    containerId,
    op,
    fields,
    baseVersion,
    dependsOn,
    state,
    errorCode,
    attempts,
    createdAt,
    label,
  ]);
}

/// The stuck changes one per item, in the order the items first appear.
///
/// A task added, ticked and unticked offline, then refused, stood in the list three
/// times under the same name. The one shown is the item's latest change, carrying
/// the fields of all of them as they were merged, its latest name and reason.
List<OutboxChange> stuckByItem(List<OutboxChange> changes) {
  final byItem = <(String, String), List<OutboxChange>>{};
  for (final change in changes) {
    byItem
        .putIfAbsent((change.entityType, change.entityId), () => [])
        .add(change);
  }
  return [
    for (final item in byItem.values)
      ...switch (item) {
        [final first, ..., final last] => [_merged(item, first, last)],
        _ => item,
      },
  ];
}

OutboxChange _merged(
  List<OutboxChange> item,
  OutboxChange first,
  OutboxChange last,
) => .new(
  mutationId: last.mutationId,
  entityType: last.entityType,
  entityId: last.entityId,
  containerType: last.containerType,
  containerId: last.containerId,
  op: last.op,
  fields: jsonEncode({
    for (final change in item) ...decodeChangeFields(change.fields),
  }),
  baseVersion: first.baseVersion,
  dependsOn: first.dependsOn,
  state: last.state,
  errorCode: item.map((change) => change.errorCode).nonNulls.lastOrNull,
  attempts: last.attempts,
  createdAt: first.createdAt,
  label: item.map((change) => change.label).nonNulls.lastOrNull,
);

/// What sits in `fields` of a stuck change — for the list of rejected changes.
Map<String, dynamic> decodeChangeFields(String json) =>
    jsonDecode(json) as Map<String, dynamic>;

/// The texts a person wrote that a change carries — a page's content, a
/// description, a note, a comment, an element's text — in that order, the empty
/// ones left out.
///
/// The list of rejected changes showed only their names: a page's text, refused
/// after its writer lost access, was gone with "Discard all", and nothing on the
/// screen let anyone copy it first.
List<String> writtenTexts(OutboxChange change) {
  final fields = decodeChangeFields(change.fields);
  return [
    for (final field in _writtenFields)
      if (fields[field] case final String text when text.trim().isNotEmpty)
        text,
  ];
}

const _writtenFields = [
  WireFields.content,
  WireFields.description,
  WireFields.note,
  WireFields.body,
  WireFields.text,
];

/// Something a backup restore left behind on this device: it had it, and the restored
/// server has it not, or older.
class LeftBehindItem {
  const LeftBehindItem({
    required this.entityType,
    required this.entityId,
    required this.label,
    required this.deleted,
    required this.leftAt,
    this.ownerId = '',
    this.place,
  });

  final String entityType;
  final String entityId;

  /// Its title or name.
  final String label;

  /// Whose it is: a list of nearly two hundred bare names did not say which were the
  /// member's own and which others had changed.
  final String ownerId;

  /// The name of what it lies in — a task's list, an event's calendar, a page's
  /// parent — or `null` at the top.
  final String? place;

  /// Deleted on this device after the backup — bringing it back deletes it again.
  final bool deleted;
  final DateTime leftAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LeftBehindItem &&
          other.entityType == entityType &&
          other.entityId == entityId &&
          other.label == label &&
          other.deleted == deleted &&
          other.leftAt == leftAt &&
          other.ownerId == ownerId &&
          other.place == place;

  @override
  int get hashCode =>
      Object.hash(entityType, entityId, label, deleted, leftAt, ownerId, place);
}
