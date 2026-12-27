import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../core/common/app_log.dart';

/// Every tap and held press in the app, for the app log — by the control it landed
/// on: its kind (`IconButton`, `SwitchListTile`) and its key, never what it says.
///
/// One listener on every pointer, so that each screen, sheet and dialog is in the log
/// without a line of its own, a new one as well. A press that moved is a scroll, a
/// drag or a pinch, and not recorded: what it changed is, as a saved change.
///
/// Its control is found after the press, from what the press hit: the elements from
/// the root down to the render object hit first. A tap that hit no control at all —
/// the background, a text — is no entry.
class AppLogTaps {
  final _down = <int, _Down>{};

  /// Listens from now on. While the log records no actions, a press costs one
  /// question; recorded, a hit test on the way down and a walk along what it hit
  /// on the way up.
  void start() =>
      GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);

  void stop() =>
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);

  void _onPointer(PointerEvent event) {
    switch (event) {
      case PointerDownEvent():
        if (!AppLog.records(.action)) return;
        // Hit where the app's own gestures are hit: on the way down. Asked again
        // on the way up, the navigator may already hold every pointer off.
        final hit = HitTestResult();
        WidgetsBinding.instance.hitTestInView(
          hit,
          event.position,
          event.viewId,
        );
        _down[event.pointer] = _Down(
          position: event.position,
          time: event.timeStamp,
          hit: hit,
          slop: computeHitSlop(event.kind, null),
        );
      case PointerMoveEvent():
        final down = _down[event.pointer];
        if (down != null &&
            (event.position - down.position).distance > down.slop) {
          _down.remove(event.pointer);
        }
      case PointerUpEvent():
        final down = _down.remove(event.pointer);
        // Before the tap's own handler: it runs once the gesture arena is swept,
        // after this route, so the screen is still the one that was tapped.
        if (down != null) _record(down, event.timeStamp - down.time);
      case PointerCancelEvent():
        _down.remove(event.pointer);
      default:
    }
  }

  void _record(_Down down, Duration held) {
    final root = WidgetsBinding.instance.rootElement;
    if (root == null) return;
    final chain = _chainTo(root, down.hit);
    if (chain == null) return;
    final touched = _touchedIn(chain);
    if (touched == null) return;
    final control = _controlAt(chain, touched);
    final isHeld = held >= holdFrom;
    AppLog.action(isHeld ? _held : _tapped, {
      _widget: _nameOf(chain[_widenedTo(chain, control)].widget),
      _key: ?_keyAbove(chain, touched),
      if (isHeld) _ms: held.inMilliseconds,
    });
  }

  /// From how long a press counts as held: the delete symbol deletes after 350 ms,
  /// and a tap lasts about 100.
  static const holdFrom = Duration(milliseconds: 300);

  static const _tapped = 'ui.tap';
  static const _held = 'ui.hold';
  static const _widget = 'widget';
  static const _key = 'key';
  static const _ms = 'ms';

  /// The elements from [root] down to the one whose render object the press hit
  /// first — the deepest of the topmost layer: a dialog's button, not the page below
  /// its barrier. `null` when none of them was found.
  ///
  /// First only the elements on the way there are walked: those whose render object
  /// holds what was hit, a transform as well, which does not report itself but its
  /// child. What a portal shows above the page — a menu, a dropdown's list — lies
  /// elsewhere in the render tree than in the element tree, below a page that was
  /// not hit: for that, and only when the first walk did not get there, every
  /// element is walked.
  static List<Element>? _chainTo(Element root, HitTestResult result) {
    final order = <RenderObject, int>{};
    final onPath = <RenderObject>{};
    for (final entry in result.path) {
      if (entry.target case final RenderObject target) {
        order.putIfAbsent(target, () => order.length);
        for (
          RenderObject? object = target;
          object != null && onPath.add(object);
          object = object.parent
        ) {}
      }
    }
    if (order.isEmpty) return null;
    final stack = <Element>[];
    List<Element>? best;
    int bestIndex = order.length;

    void visit(Element element, {required bool everything}) {
      if (element is RenderObjectElement) {
        final object = element.renderObject;
        if (!everything && !onPath.contains(object)) return;
        final index = order[object];
        if (index != null && index < bestIndex) {
          bestIndex = index;
          best = [...stack, element];
        }
      }
      stack.add(element);
      element.visitChildElements(
        (child) => visit(child, everything: everything),
      );
      stack.removeLast();
    }

    visit(root, everything: false);
    if (bestIndex > 0) visit(root, everything: true);
    return best;
  }

  /// Where in [chain] the press was taken: the deepest control, or the deepest
  /// gesture that reacts to a tap or a held press — a row's own, the delete
  /// symbol's. A list's scrolling reacts to neither.
  static int? _touchedIn(List<Element> chain) {
    for (int index = chain.length - 1; index >= 0; index--) {
      final widget = chain[index].widget;
      if (_isPublicControl(widget) || _reactsToPress(widget)) return index;
    }
    return null;
  }

  /// The control the [touched] part belongs to: the nearest public one above it —
  /// a `TextButton`, not the ink inside it nor the `_IconButtonM3` an `IconButton`
  /// is built from —, or else the ink well or gesture detector the app placed there.
  static int _controlAt(List<Element> chain, int touched) {
    int? nearest(int reach, bool Function(Widget widget) test) {
      final from = (touched - reach).clamp(0, touched);
      for (int index = touched; index >= from; index--) {
        if (test(chain[index].widget)) return index;
      }
      return null;
    }

    return nearest(_controlReach, _isPublicControl) ??
        nearest(_inkReach, (widget) => widget is InkResponse) ??
        nearest(_detectorReach, (widget) => widget is GestureDetector) ??
        touched;
  }

  /// How far above the part touched its control may lie: a button builds some 35
  /// elements around the gesture detector inside it.
  static const _controlReach = 48;

  /// An ink well builds about a dozen around its gesture detector, and a gesture
  /// detector the raw one right below it.
  static const _inkReach = 16;
  static const _detectorReach = 1;

  /// The control as the screen made it: "Undo" is a `SnackBarAction`, not the
  /// `TextButton` it is built from, a switch in a row the `SwitchListTile`. None
  /// that holds other controls of its own: a button in an opened `ExpansionTile`
  /// would be named after the tile.
  static int _widenedTo(List<Element> chain, int control) {
    // Only the rail's own ink: a button beside its destinations stays itself.
    final railed = !_isPublicControl(chain[control].widget);
    final reach = (control - (railed ? _railReach : _wrapperReach)).clamp(
      0,
      control,
    );
    for (int index = control - 1; index >= reach; index--) {
      final widget = chain[index].widget;
      if (railed && widget is NavigationRail) return index;
      if (control - index <= _wrapperReach && _isWrapper(widget)) return index;
    }
    return control;
  }

  /// How many elements above a control the one that built it may lie.
  static const _wrapperReach = 24;

  /// The rail lies farther above its destinations' ink, some 33 elements: wider
  /// for every wrapper, a field's clear button would be named after the field. Its
  /// destinations are no widgets of their own; which one was chosen, the page
  /// opened next says.
  static const _railReach = 40;

  /// The nearest key that names something at or above the part touched: its own
  /// (`account-app-log`, the delete symbol's) or its row's (a task's id).
  static String? _keyAbove(List<Element> chain, int touched) {
    final reach = (touched - _keyReach).clamp(0, touched);
    for (int index = touched; index >= reach; index--) {
      if (_nameOfKey(chain[index].widget.key) case final name?) return name;
    }
    return null;
  }

  /// How many elements above a control its row's key may lie.
  static const _keyReach = 64;

  /// A key as it is written into the log — only one that is a plain name, with an
  /// id at most: what has a space, a letter beyond ASCII or a slash in it may be a
  /// title or a path, and is left out. So is a number: it may be a hash of what is
  /// shown, as the key of a text with links is of their titles.
  static String? _nameOfKey(Key? key) => switch (key) {
    ValueKey<String>(:final value) when _plainName.hasMatch(value) => value,
    _ => null,
  };

  static final _plainName = RegExp(r'^[A-Za-z0-9._:-]{1,96}$');

  /// A widget's type without its type arguments: `PopupMenuItem`, not
  /// `PopupMenuItem<String>`.
  static String _nameOf(Widget widget) {
    final name = widget.runtimeType.toString();
    final generic = name.indexOf('<');
    return generic < 0 ? name : name.substring(0, generic);
  }

  // In the browser the names are shortened and none starts with `_`: there a
  // private control may stand for the public one, under a name that says little
  // anyway.
  static bool _isPublicControl(Widget widget) =>
      !_nameOf(widget).startsWith('_') && _isControl(widget);

  static bool _isControl(Widget widget) =>
      widget is ButtonStyleButton ||
      widget is IconButton ||
      widget is FloatingActionButton ||
      widget is ListTile ||
      widget is Switch ||
      widget is Checkbox ||
      widget is Radio<Object?> ||
      widget is Slider ||
      widget is RawChip ||
      widget is EditableText;

  static bool _reactsToPress(Widget widget) => switch (widget) {
    InkResponse() =>
      widget.onTap != null ||
          widget.onTapDown != null ||
          widget.onLongPress != null ||
          widget.onDoubleTap != null,
    GestureDetector() =>
      widget.onTap != null ||
          widget.onTapDown != null ||
          widget.onTapUp != null ||
          widget.onLongPress != null ||
          widget.onLongPressStart != null ||
          widget.onDoubleTap != null ||
          widget.onSecondaryTap != null,
    RawGestureDetector() => widget.gestures.keys.any(
      _pressRecognizers.contains,
    ),
    _ => false,
  };

  static const _pressRecognizers = {
    TapGestureRecognizer,
    LongPressGestureRecognizer,
    DoubleTapGestureRecognizer,
  };

  static bool _isWrapper(Widget widget) =>
      widget is SnackBarAction ||
      widget is SwitchListTile ||
      widget is CheckboxListTile ||
      widget is RadioListTile<Object?> ||
      widget is PopupMenuItem<Object?> ||
      widget is PopupMenuButton<Object?> ||
      widget is MenuItemButton ||
      widget is SubmenuButton ||
      widget is DropdownButton<Object?> ||
      widget is DropdownMenuItem<Object?> ||
      widget is SegmentedButton<Object?> ||
      widget is ChoiceChip ||
      widget is FilterChip ||
      widget is ActionChip ||
      widget is InputChip ||
      widget is Tab ||
      widget is NavigationDestination ||
      widget is NavigationDrawerDestination ||
      widget is BackButton ||
      widget is CloseButton ||
      widget is TextField;
}

/// A pointer that is down and has not moved beyond a tap.
final class const _Down({
  required final Offset position,
  required final Duration time,

  /// What the press landed on, deepest first.
  required final HitTestResult hit,

  /// How far it may move and still be a tap: a finger farther than a mouse.
  required final double slop,
});
