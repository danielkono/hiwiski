import '../common/calendar_days.dart';
import '../common/recurrence.dart';

/// The occurrences of a recurring task.
///
/// A recurring task carries its rule and its first date; its occurrences are worked
/// out when shown. Ticking one off records it as an occurrence of its own
/// (`TODO_OCCURRENCE`) — the task itself stays open, and the next occurrence becomes
/// the one it is due on. Recorded, not a field on the task: two devices ticking off
/// different dates offline both get through, and a member who may only check off
/// may tick it — moving the task's due date would need write access.
abstract final class Series {
  /// The first occurrence from [start] on that is not in [settled] — ticked off or
  /// skipped — or `null` when every one is, or the rule is none the devices expand.
  ///
  /// [settled] holds days (midnight). The search reaches four years past the last
  /// settled day: far enough for every rule the app writes.
  static DateTime? firstOpen({
    required String rrule,
    required DateTime start,
    required Set<DateTime> settled,
    Recurrence recurrence = const Recurrence(),
  }) {
    if (!Recurrence.expandable(rrule)) return null;
    final first = startOfDay(start);
    final last = settled.fold(first, (a, b) => b.isAfter(a) ? b : a);
    for (final date in recurrence.expand(
      rrule: rrule,
      start: first,
      timeZone: utcTimeZone,
      from: first,
      to: addDays(last, _horizonDays),
    )) {
      final day = startOfDay(date);
      if (!settled.contains(day)) return day;
    }
    return null;
  }

  /// Whether [rrule] makes a task a series.
  static bool repeats(String? rrule) =>
      rrule != null && rrule.trim().isNotEmpty && Recurrence.expandable(rrule);

  static const _horizonDays = 367 * 4;
}
