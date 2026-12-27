import 'package:flutter/widgets.dart';

/// The way from an error on screen to the app log, handed down by the composition
/// root: `core/ui` knows no routes.
///
/// Opened with the error's reference, it shows the entries; without one — the log
/// recorded nothing — its page, where it is switched on.
class AppLogScope extends InheritedWidget {
  const AppLogScope({super.key, required this.onOpen, required super.child});

  /// `null` where there is no log to open: the demo.
  final void Function(String? reference)? onOpen;

  static void Function(String? reference)? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppLogScope>()?.onOpen;

  @override
  bool updateShouldNotify(AppLogScope oldWidget) => onOpen != oldWidget.onOpen;
}
