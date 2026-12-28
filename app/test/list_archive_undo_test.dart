import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/features/todo/checklist/view/checklist_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// **"Undo" after archiving a list brings it back** — the list's page is closed by
/// then, and "Undo" went through that page: on the web every tap afterwards failed
/// until the page was reloaded.
void main() {
  late HiwiskiDatabase db;
  late LocalSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await LocalSettings.open();
    db = HiwiskiDatabase(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  Future<void> settle(WidgetTester tester) async {
    for (int i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('archived, closed, and brought back by "Undo"', (tester) async {
    late String listId;
    await tester.runAsync(() async {
      final container = ProviderContainer(
        retry: noRetry,
        overrides: [
          databaseProvider.overrideWithValue(db),
          localSettingsProvider.overrideWithValue(settings),
        ],
      );
      listId = await container
          .read(todoRepositoryProvider)
          .createList(name: 'Chores', kind: ListKinds.standard);
      container.dispose();
    });
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/tasks/list',
      routes: [
        GoRoute(
          path: '/tasks',
          builder: (context, state) => const Scaffold(body: Text('Lists')),
          routes: [
            GoRoute(
              path: 'list',
              builder: (context, state) => ChecklistScreen(listId: listId),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        retry: noRetry,
        overrides: [
          databaseProvider.overrideWithValue(db),
          localSettingsProvider.overrideWithValue(settings),
        ],
        child: MaterialApp.router(
          theme: HiwiskiTheme.light(),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          locale: const Locale('en'),
          routerConfig: router,
        ),
      ),
    );
    await settle(tester);

    await tester.ensureVisible(find.text('Archive list'));
    await tester.pump();
    await tester.tap(find.text('Archive list'));
    await settle(tester);
    expect(find.text('Lists'), findsOneWidget);
    expect(find.byType(ChecklistScreen), findsNothing);

    await tester.tap(find.text('Undo'));
    await settle(tester);

    final list = await tester.runAsync(
      () => (db.select(
        db.todoLists,
      )..where((row) => row.id.equals(listId))).getSingle(),
    );
    expect(list?.archivedAt, isNull);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });
}
