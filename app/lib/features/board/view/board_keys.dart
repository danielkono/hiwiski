import 'package:flutter/widgets.dart';

/// The keys the tests find this area's widgets by.
abstract final class BoardKeys {
  static const widgetKanbanBoard = ValueKey('widget-kanban-board');
  static const widgetKanbanColumn = ValueKey('widget-kanban-column');
  static const widgetKanbanOneColumn = ValueKey('widget-kanban-one-column');
  static const widgetNoteText = ValueKey('widget-note-text');

  /// The board's choice of a pinboard, in the settings of start and dashboard.
  static const pinboardField = ValueKey('board-pinboard-field');

  /// "Choose part" and "Whole pinboard" for the part of it the board opens on.
  static const pinboardArea = ValueKey('board-pinboard-area');
  static const pinboardAreaReset = ValueKey('board-pinboard-area-reset');

  static const _widgetKanbanCard = 'widget-kanban-card-';
  static ValueKey<String> widgetKanbanCard(String id) =>
      .new('$_widgetKanbanCard$id');

  static const _widgetTodo = 'widget-todo-';
  static ValueKey<String> widgetTodo(String id) => .new('$_widgetTodo$id');
}
