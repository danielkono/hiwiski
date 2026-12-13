import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Brings a row just added into view — a new card at the end of a long column, a
/// new task in a long list: added below the fold it seemed not to have been added.
/// The same for rows a deletion's "Undo" brings back.
///
/// [expect] when the add is sent, with the rows there are now; the next row whose id
/// was not among them is the new one, and [keyOf] gives it the key [reveal] scrolls
/// to. [expectBack] before an "Undo", with the rows it brings back. A row from
/// elsewhere (the sync, another device) is not followed.
class NewRowReveal {
  /// How long an add is waited for: one that failed does not make a row synced in
  /// minutes later jump into view.
  static const _patience = Duration(seconds: 10);

  /// How many frames the list is moved toward the row before giving up.
  static const _attempts = 6;

  final _key = GlobalKey();
  bool Function(String id)? _awaited;
  DateTime? _since;
  String? _target;

  /// An add is on its way; [ids] are the rows before it.
  void expect(Iterable<String> ids) {
    final before = ids.toSet();
    _awaited = (id) => !before.contains(id);
    _since = clock.now();
  }

  /// An "Undo" is on its way; [ids] are the rows it brings back.
  void expectBack(Iterable<String> ids) {
    final back = ids.toSet();
    _awaited = back.contains;
    _since = clock.now();
  }

  /// The key for the row with [id] — only the newest one has it, and keeps it: taken
  /// away, the row would be built anew.
  Key? keyOf(String id) => id == _target ? _key : null;

  /// Looks for the new row — or the first one back — among [ids], in their order,
  /// and scrolls to it once it is laid out. Rows are built as they come into view: while the new one has not been
  /// built, the list behind [position] moves toward it — to its share of the list.
  void reveal(
    List<String> ids, {
    required ScrollPosition? Function() position,
  }) {
    final awaited = _awaited;
    final since = _since;
    if (awaited == null || since == null) return;
    if (clock.now().difference(since) > _patience) {
      _awaited = null;
      return;
    }
    final index = ids.indexWhere(awaited);
    if (index < 0) return;
    _awaited = null;
    _target = ids[index];
    final share = ids.length < 2 ? 1.0 : index / (ids.length - 1);
    _scroll(share, position, _attempts);
  }

  void _scroll(double share, ScrollPosition? Function() position, int left) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _key.currentContext;
      if (context != null && context.mounted) {
        _bringIntoView(context);
        return;
      }
      final scroll = position();
      if (scroll == null || left == 0) return;
      scroll.jumpTo(
        scroll.minScrollExtent +
            (scroll.maxScrollExtent - scroll.minScrollExtent) * share,
      );
      _scroll(share, position, left - 1);
    });
  }

  /// Moves the row's own list just far enough for all of the row to be seen — not
  /// at all while it is. [Scrollable.ensureVisible] put the row in the middle of
  /// every scrollable around it: on the phone a Kanban board lies in a page that
  /// scrolls on to the list's details below it, and a card added to a column took
  /// the whole board up with it, and a row at the end of a list pulled the details
  /// below it into view.
  void _bringIntoView(BuildContext row) {
    final box = row.findRenderObject();
    final position = Scrollable.maybeOf(row)?.position;
    if (box == null || !box.attached || position == null) return;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null) return;
    // The row at the list's top edge, and at its bottom edge: between the two it
    // is seen whole, or as much of it as the list has room for.
    final atTop = viewport.getOffsetToReveal(box, 0).offset;
    final atBottom = viewport.getOffsetToReveal(box, 1).offset;
    final to = clampDouble(
      clampDouble(
        position.pixels,
        math.min(atTop, atBottom),
        math.max(atTop, atBottom),
      ),
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (to == position.pixels) return;
    // Nothing waits for the scroll, and it cannot fail.
    position
        .animateTo(
          to,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        )
        .ignore();
  }
}
