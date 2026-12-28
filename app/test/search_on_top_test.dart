import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hiwiski/core/routing/routes.dart';
import 'package:material_ui/material_ui.dart';

/// **Search lies on top of the page it was opened from.** Opened in its place, "Back"
/// from search led to the start page — from the task lists too — and the bar below
/// jumped to "Start".
void main() {
  testWidgets('back from search returns to the page below', (tester) async {
    final router = GoRouter(
      initialLocation: '/tasks',
      routes: [
        GoRoute(
          path: '/tasks',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => SearchRoute.open(context),
              child: const Text('Tasks'),
            ),
          ),
        ),
        GoRoute(
          path: const SearchRoute().location,
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => SearchRoute.open(context),
              child: const Text('Search'),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    expect(find.text('Search'), findsOneWidget);

    // Not a second time over itself.
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    router.pop();
    await tester.pumpAndSettle();

    expect(find.text('Tasks'), findsOneWidget);
    expect(router.canPop(), isFalse);
  });
}
