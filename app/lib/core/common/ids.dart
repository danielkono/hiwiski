import 'package:clock/clock.dart';
import 'package:uuid/data.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// A new id for anything the client creates.
///
/// UUIDv7: it sorts by time, so the outbox order is already in the IDs.
/// Shared vocabulary: the domain needs it as much as the outbox.
///
/// The time comes from `clock`, not from the package's own reading of the system
/// clock: the id also says when something was created ("Created …" in the info
/// panel), and a test that fixes the day must fix that too.
String newId() =>
    _uuid.v7(config: V7Options(clock.now().millisecondsSinceEpoch, null));

/// The id of the occurrence of the recurring task [todoId] on [day]: the same on
/// every device. The server keeps one occurrence per task and day; two devices that
/// tick off the same day offline then write one item instead of two that collide.
String occurrenceId(String todoId, DateTime day) => _uuid.v5(
  _occurrenceNamespace,
  '$todoId/${day.year}-${day.month}-${day.day}',
);

/// A fixed namespace for [occurrenceId] — any UUID, but never another.
const _occurrenceNamespace = '5d8f1c62-7b6e-4c1a-9f3e-2a4b8c6d0e17';
