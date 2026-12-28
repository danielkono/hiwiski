import '../../domain/board/widget_kinds.dart';
import '../l10n/generated/app_localizations.dart';

/// The name of a tile kind — in the add menu, on the start screen and on a tile.
String widgetKindLabel(L l, WidgetKind kind) => switch (kind) {
  .clock => l.widgetClock,
  .calendar => l.widgetCalendar,
  .calendarWeek => l.widgetCalendarWeek,
  .todoLists => l.widgetTodoLists,
  .todoList => l.widgetTodoList,
  .kanbanBoard => l.widgetKanban,
  .shoppingList => l.widgetShoppingList,
  .recipe => l.widgetRecipe,
  .wikiPage => l.widgetWikiPage,
  _ => l.widgetNote,
};
