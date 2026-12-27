import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/app_log_taps.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/core/common/app_log.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/features/todo/checklist/view/checklist_screen.dart';
import 'package:hiwiski/features/todo/view/list_info.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/collected_log.dart';

/// **"Undo" brings a task deleted from its row back** — in the task list too, where
/// the row that offered it is gone by the time "Undo" is tapped.
void main() {
  late HiwiskiDatabase db;
  late LocalSettings settings;
  late String listId;
  late String todoId;
  late String belowId;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await LocalSettings.open();
    db = HiwiskiDatabase(NativeDatabase.memory());
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        databaseProvider.overrideWithValue(db),
        localSettingsProvider.overrideWithValue(settings),
      ],
    );
    final todos = container.read(todoRepositoryProvider);
    listId = await todos.createList(name: 'Chores', kind: ListKinds.standard);
    todoId = await todos.createTodo(listId: listId, title: 'Clean windows');
    belowId = await todos.createTodo(listId: listId, title: 'Water plants');
    container.dispose();
  });

  tearDown(() => db.close());

  Future<void> settle(WidgetTester tester) async {
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openList(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: noRetry,
        overrides: [
          databaseProvider.overrideWithValue(db),
          localSettingsProvider.overrideWithValue(settings),
        ],
        child: MaterialApp(
          theme: HiwiskiTheme.light(),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          locale: const Locale('en'),
          home: ChecklistScreen(listId: listId),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> holdDelete(WidgetTester tester, String id) async {
    final press = await tester.startGesture(
      tester.getCenter(find.byKey(ValueKey('delete-todo-$id'))),
    );
    await tester.pump(const Duration(milliseconds: 400));
    // Stamped as a device stamps it: the app log tells a held press by its length.
    await press.up(timeStamp: const Duration(milliseconds: 400));
    await settle(tester);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }

  testWidgets('undo in the task list brings the task back', (tester) async {
    await openList(tester);
    expect(find.text('Clean windows'), findsOneWidget);

    await holdDelete(tester, todoId);
    expect(find.text('Clean windows'), findsNothing);

    await tester.tap(find.text('Undo'));
    await settle(tester);

    expect(find.text('Clean windows'), findsOneWidget);
    await leave(tester);
  });

  // The rows were matched to the list by their place, not their task: the row that
  // moved up into a deleted one's place took over its finished removal and was
  // shown at no height — as if deleted with it. "Undo" brought both back.
  testWidgets('the row below a deleted one stays in sight', (tester) async {
    await openList(tester);

    await holdDelete(tester, todoId);
    expect(find.text('Clean windows'), findsNothing);
    expect(find.text('Water plants').hitTestable(), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(find.text('Clean windows').hitTestable(), findsOneWidget);
    expect(find.text('Water plants').hitTestable(), findsOneWidget);

    await holdDelete(tester, belowId);
    expect(find.text('Clean windows').hitTestable(), findsOneWidget);
    expect(find.text('Water plants'), findsNothing);

    // Taken back as well: nothing is left to be deleted once the test is over.
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(find.text('Water plants').hitTestable(), findsOneWidget);
    await leave(tester);
  });

  // A real list, as the app log sees it: what was held and taken back, by the
  // controls' kinds and keys, never a task's title.
  testWidgets('the app log follows the delete symbol and "Undo"', (
    tester,
  ) async {
    final sink = CollectedLog();
    AppLog.attach(sink);
    addTearDown(() => AppLog.attach(null));
    final taps = AppLogTaps()..start();
    addTearDown(taps.stop);
    await openList(tester);

    await holdDelete(tester, todoId);
    await tester.tap(find.text('Undo'));
    await settle(tester);

    final actions = [
      for (final event in sink.events)
        if (event.kind == .action) event,
    ];
    expect([
      for (final action in actions) action.event,
    ], equals(['ui.hold', 'change.deleting', 'ui.tap', 'change.undone']));
    expect(
      [for (final action in actions) action.fields],
      equals([
        {
          'widget': 'RawGestureDetector',
          'key': 'delete-todo-$todoId',
          'ms': 400,
        },
        {'entity': EntityTypes.todo, 'id': todoId},
        {'widget': 'SnackBarAction'},
        {'entity': EntityTypes.todo, 'id': todoId},
      ]),
    );
    expect(
      '${[for (final action in actions) action.fields]}',
      isNot(contains('Clean windows')),
    );
    await leave(tester);
  });

  // On the phone the info area sits below the rows; an empty list left it out, and
  // with it renaming, archiving, deleting and turning it into a board.
  testWidgets('an empty list on the phone still has its info area', (
    tester,
  ) async {
    final emptyId = (await tester.runAsync(() async {
      final container = ProviderContainer(
        retry: noRetry,
        overrides: [
          databaseProvider.overrideWithValue(db),
          localSettingsProvider.overrideWithValue(settings),
        ],
      );
      final id = await container
          .read(todoRepositoryProvider)
          .createList(name: 'Empty', kind: ListKinds.standard);
      container.dispose();
      return id;
    }))!;
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: noRetry,
        overrides: [
          databaseProvider.overrideWithValue(db),
          localSettingsProvider.overrideWithValue(settings),
        ],
        child: MaterialApp(
          theme: HiwiskiTheme.light(),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          locale: const Locale('en'),
          home: ChecklistScreen(listId: emptyId),
        ),
      ),
    );
    await settle(tester);

    expect(find.byType(ListInfo), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });
}
