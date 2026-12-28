import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// **An action on a dialog already closed goes nowhere.**
///
/// A closed dialog stays on the screen until the next frame is drawn. Flutter holds
/// back touches in between, but not the actions of the semantics tree — and a
/// browser with the semantics on delivers every click as one, as a screen reader
/// does. A double click on "Create" ran it twice: the calendar was created twice,
/// and the second close took the page below along, which left the app blank. From
/// a close on, until the frame that shows it, no semantics action goes through.
class PopGuard extends NavigatorObserver {
  static bool _closing = false;
  static bool _installed = false;

  /// Puts the guard between [dispatcher] and the actions it delivers — once,
  /// after the binding took them over.
  static void install(PlatformDispatcher dispatcher) {
    if (_installed) return;
    _installed = true;
    final deliver = dispatcher.onSemanticsActionEvent;
    dispatcher.onSemanticsActionEvent = (event) {
      if (_closing) return;
      deliver?.call(event);
    };
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _closed();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _closed();

  static void _closed() {
    if (_closing) return;
    _closing = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _closing = false)
      ..ensureVisualUpdate();
  }
}
