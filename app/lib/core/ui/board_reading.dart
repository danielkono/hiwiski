import 'package:flutter/widgets.dart';

/// Content shown on the wall tablet — a pinboard on its dashboard.
///
/// It is looked at, moved around and ticked off: a task's box ticks, a card moves to
/// another column. **Nothing opens and no text changes** — a tap on a link, a row, a
/// title or an event does nothing, and the boxes in a text (a note, a page, a
/// description) do not tick, since ticking them edits the text. A tablet nobody stands
/// at has no way back from a page that opened, and no one to close it. The places
/// that open or tick ask [within] themselves, so whatever a pinboard shows inside it
/// — a list, a page, a task, a week — follows without being told. On the start page
/// the same pinboard is read as on its own page.
class BoardReading extends InheritedWidget {
  const BoardReading({super.key, required super.child});

  /// Whether [context] lies within content shown on a board.
  static bool within(BuildContext context) =>
      context.getInheritedWidgetOfExactType<BoardReading>() != null;

  @override
  bool updateShouldNotify(BoardReading oldWidget) => false;
}
