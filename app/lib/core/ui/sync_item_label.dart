import '../../domain/board/widget_kinds.dart';
import '../common/wire.dart';
import '../l10n/generated/app_localizations.dart';
import 'widget_kind_label.dart';

/// What an item is called in the lists of changes — what did not sync, what a backup
/// restore left behind: its own label, or, without one, its kind of item. A
/// pinboard's stroke, picture or unlabelled connection has no words of its own, and its
/// type's code stood there, or nothing. **An unknown type stays visible**, as an
/// unknown field does in the history.
///
/// A start page's tile is named by its kind: its label is the kind's code, and
/// "CALENDAR_WEEK" stood in the list of what was refused.
String syncItemLabel(L l, String entityType, String? label) {
  final own = label?.trim() ?? '';
  if (entityType == EntityTypes.widget) {
    if (WidgetKind.tryParse(own) case final kind?) {
      return widgetKindLabel(l, kind);
    }
  }
  if (own.isNotEmpty) return own;
  return switch (entityType) {
    EntityTypes.pinboardNode => l.syncItemPinboardElement,
    EntityTypes.pinboardEdge => l.syncItemPinboardConnection,
    _ => entityType,
  };
}
