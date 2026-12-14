import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/ui/new_row_reveal.dart';

/// **A row just added comes into view** — also at the end of a long list whose rows
/// are built as they come into view.
void main() {
  Future<void> pumpList(
    WidgetTester tester,
    List<String> ids,
    NewRowReveal reveal,
    ScrollController scroll,
  ) async {
    reveal.reveal(
      ids,
      position: () => scroll.hasClients ? scroll.position : null,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ListView.builder(
          controller: scroll,
          itemCount: ids.length,
          itemBuilder: (context, index) => SizedBox(
            key: reveal.keyOf(ids[index]),
            height: 60,
            child: Text(ids[index]),
          ),
        ),
      ),
    );
  }

  testWidgets('the new row at the end is scrolled to', (tester) async {
    final reveal = NewRowReveal();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final ids = [for (int i = 0; i < 100; i++) 'row $i'];
    await pumpList(tester, ids, reveal, scroll);
    expect(find.text('row 99'), findsNothing);

    reveal.expect(ids);
    await pumpList(tester, [...ids, 'new'], reveal, scroll);
    await tester.pumpAndSettle();

    expect(find.text('new'), findsOneWidget);
  });

  testWidgets('a row "Undo" brings back is scrolled to', (tester) async {
    final reveal = NewRowReveal();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final ids = [for (int i = 0; i < 100; i++) 'row $i'];
    await pumpList(tester, [...ids]..remove('row 90'), reveal, scroll);
    expect(find.text('row 90'), findsNothing);

    reveal.expectBack(['row 90']);
    await pumpList(tester, ids, reveal, scroll);
    await tester.pumpAndSettle();

    expect(find.text('row 90'), findsOneWidget);
  });

  testWidgets('the list moves only until the new row is seen whole', (
    tester,
  ) async {
    final reveal = NewRowReveal();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final ids = [for (int i = 0; i < 100; i++) 'row $i'];
    await pumpList(tester, ids, reveal, scroll);

    reveal.expect(ids);
    await pumpList(tester, [...ids, 'new'], reveal, scroll);
    await tester.pumpAndSettle();

    // At the bottom edge, not in the middle with the space below it empty.
    final view = tester.getRect(find.byType(ListView));
    expect(tester.getRect(find.text('new')).bottom, equals(view.bottom));
  });

  testWidgets('a new row already in view moves nothing', (tester) async {
    final reveal = NewRowReveal();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final ids = [for (int i = 0; i < 100; i++) 'row $i'];
    await pumpList(tester, ids, reveal, scroll);
    scroll.jumpTo(600);
    await tester.pump();

    // Brought back by "Undo" where it is seen.
    reveal.expectBack(['row 12']);
    await pumpList(tester, ids, reveal, scroll);
    await tester.pumpAndSettle();

    expect(scroll.offset, equals(600));
  });

  // On the phone a Kanban board lies in a page that scrolls on to the list's details
  // below it: a card added to a column took the whole board up with it.
  testWidgets('a scrollable around the list stays where it is', (tester) async {
    final reveal = NewRowReveal();
    final inner = ScrollController();
    final outer = ScrollController();
    addTearDown(inner.dispose);
    addTearDown(outer.dispose);
    Future<void> pump(List<String> ids) async {
      reveal.reveal(
        ids,
        position: () => inner.hasClients ? inner.position : null,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              controller: outer,
              child: Column(
                children: [
                  SizedBox(
                    height: constraints.maxHeight,
                    child: ListView.builder(
                      controller: inner,
                      itemCount: ids.length,
                      itemBuilder: (context, index) => SizedBox(
                        key: reveal.keyOf(ids[index]),
                        height: 60,
                        child: Text(ids[index]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 800, child: Text('details')),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final ids = [for (int i = 0; i < 100; i++) 'row $i'];
    await pump(ids);
    reveal.expect(ids);
    await pump([...ids, 'new']);
    await tester.pumpAndSettle();

    expect(find.text('new'), findsOneWidget);
    expect(outer.offset, equals(0));
  });

  testWidgets('a row from elsewhere is not followed', (tester) async {
    final reveal = NewRowReveal();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final ids = [for (int i = 0; i < 100; i++) 'row $i'];
    await pumpList(tester, ids, reveal, scroll);

    await pumpList(tester, [...ids, 'synced'], reveal, scroll);
    await tester.pumpAndSettle();

    expect(scroll.offset, equals(0));
  });
}
