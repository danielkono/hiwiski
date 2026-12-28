import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/ui/pop_guard.dart';
import 'package:material_ui/material_ui.dart';

/// **A double click on a dialog's button closes the dialog, nothing more.** With the
/// semantics on, a browser delivers a click as an action of the semantics tree, and
/// the second one reached the button of the dialog the first had closed: "Create"
/// ran twice, and the second close took the page below along — the app went blank.
void main() {
  setUpAll(
    () =>
        PopGuard.install(TestWidgetsFlutterBinding.instance.platformDispatcher),
  );

  Future<void> open(WidgetTester tester) async {
    _Calendars.closes = 0;
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [PopGuard()],
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (context) => const _Calendars()),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New calendar'));
    await tester.pumpAndSettle();
  }

  /// Taps [finder] as the browser does, through the platform's semantics actions.
  void tapBySemantics(WidgetTester tester, Finder finder) {
    final node = tester.getSemantics(finder);
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: .tap,
        viewId: tester.view.viewId,
        nodeId: node.id,
      ),
    );
  }

  testWidgets('the second click of a double click goes nowhere', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    final create = find.text('Create');

    // Both before the next frame, as a browser delivers a double click.
    tapBySemantics(tester, create);
    tapBySemantics(tester, create);
    await tester.pumpAndSettle();

    expect(_Calendars.closes, equals(1));
    expect(find.text('New calendar'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('an action after the next frame goes through again', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    tapBySemantics(tester, find.text('Create'));
    await tester.pumpAndSettle();

    tapBySemantics(tester, find.text('New calendar'));
    await tester.pumpAndSettle();

    expect(find.text('Create'), findsOneWidget);
    semantics.dispose();
  });
}

/// A page whose dialog's "Create" closes it, counting every close.
class _Calendars extends StatelessWidget {
  const _Calendars();

  static int closes = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: TextButton(
      onPressed: () => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          actions: [
            TextButton(
              onPressed: () {
                closes++;
                Navigator.of(context).pop();
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
      child: const Text('New calendar'),
    ),
  );
}
