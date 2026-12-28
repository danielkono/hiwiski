import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/features/todo/detail/view/todo_detail_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// **A task assigned to a member in a list not shared with them opens.** The server
/// gives the assignee the task and not its list; the page said "This no longer
/// exists" and Back led to an empty list page.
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

  testWidgets('it shows its title, without a list to go to', (tester) async {
    await tester.runAsync(
      () => db
          .into(db.todos)
          .insert(
            TodosCompanion.insert(
              id: 'card',
              ownerId: 'lena',
              version: const Value(4),
              listId: 'gifts',
              title: const Value('Karte fuer Oma malen'),
              entityKey: const Value('TD-258'),
            ),
          ),
    );
    tester.view.physicalSize = const Size(900, 1200);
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
          home: const Scaffold(body: TodoDetailScreen(todoId: 'card')),
        ),
      ),
    );
    await settle(tester);

    expect(find.text('Karte fuer Oma malen'), findsWidgets);
    expect(find.textContaining('no longer exists'), findsNothing);
    expect(find.text('TD-258'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });
}
