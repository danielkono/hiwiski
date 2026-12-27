import 'package:flutter/widgets.dart';

/// "Try again" for every error that has none of its own.
///
/// A screen's error offered "Try again" only where the screen thought of it, and the
/// start page did not: a failure that had long passed stayed on it until the app was
/// force-quit. The app hands down here how to ask again for whatever failed, and an
/// error without a retry of its own takes it.
class RetryScope extends InheritedWidget {
  const RetryScope({super.key, required this.onRetry, required super.child});

  final VoidCallback onRetry;

  /// The retry around [context], or `null` outside the app — in a test, a scene.
  static VoidCallback? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RetryScope>()?.onRetry;

  @override
  bool updateShouldNotify(RetryScope oldWidget) => onRetry != oldWidget.onRetry;
}
