import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/features/todo/shopping/view/shopping_screen.dart';
import 'package:hiwiski/features/todo/view/quick_entry_bar.dart';
import 'package:material_ui/material_ui.dart';

import 'a11y/a11y_world.dart';
import 'a11y/screens_a11y_test.dart' show settle, unmount;

/// **A new shopping entry is scrolled to where its category shows it** — not to
/// the end of the page, where an entry for the first category is not.
void main() {
  setUp(mockPlugins);
  tearDown(unmockPlugins);

  testWidgets('an entry for the first category scrolls up to it', (
    tester,
  ) async {
    final world = (await tester.runAsync(A11yWorld.create))!;
    addTearDown(() async {
      await unmount(tester);
      await tester.runAsync(world.close);
    });
    // Enough entries without a category for the page to scroll: they come under
    // "Other", after "Bread" (Bakery, the first category the app shows).
    await tester.runAsync(() async {
      final container = ProviderContainer(
        retry: noRetry,
        overrides: world.overrides(annaSession),
      );
      try {
        // The categories and products, as the sync brings them.
        await container.read(catalogRepositoryProvider).refresh();
        final todos = container.read(todoRepositoryProvider);
        for (int i = 0; i < 30; i++) {
          await todos.createTodo(
            listId: world.id('shopping'),
            title: 'Item $i',
          );
        }
      } finally {
        container.dispose();
      }
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      a11yApp(
        overrides: world.overrides(annaSession),
        home: ShoppingScreen(listId: world.id('shopping')),
      ),
    );
    await settle(tester);

    // At the end of the page, where the last entry was added.
    final page = tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    page.jumpTo(page.maxScrollExtent);
    await settle(tester);
    expect(find.text('Bread', findRichText: true), findsNothing);

    // "Rye bread" finds the product "Bread": Bakery, at the top.
    await tester.enterText(
      find.descendant(
        of: find.byType(QuickEntryBar),
        matching: find.byType(TextField),
      ),
      'Rye bread',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);

    final view = tester.getRect(find.byType(CustomScrollView).first);
    final row = tester.getRect(find.text('Rye bread', findRichText: true));
    expect(row.top, greaterThanOrEqualTo(view.top));
    expect(row.bottom, lessThanOrEqualTo(view.bottom));
    expect(page.pixels, lessThan(page.maxScrollExtent));
    await unmount(tester);
  });
}
