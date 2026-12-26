import '../../../../core/l10n/generated/app_localizations.dart';

/// "15 min", "6 h", "3 days" — how far back the app log reaches.
String retentionLabel(L l, Duration retention) {
  if (retention.inHours < 1) return l.appLogMinutes(retention.inMinutes);
  if (retention.inHours <= _hoursUpTo) return l.appLogHours(retention.inHours);
  return l.appLogDays(retention.inDays);
}

/// A day reads better as 24 hours: "24 h" next to "6 h".
const _hoursUpTo = 24;
