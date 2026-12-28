import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/features/todo/checklist/view/checklist_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **Archiving someone else's list asks first.** A member who may write to Ben's
/// list archived it with one tap — gone for the whole family, Ben included.
void main() {
  late HiwiskiDatabase db;

  setUp(() async {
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

  Future<void> open(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await tester.runAsync(LocalSettings.open);
    await tester.runAsync(
      () => db
          .into(db.todoLists)
          .insert(
            TodoListsCompanion.insert(
              id: 'chores',
              ownerId: 'ben',
              name: const Value('Chores'),
              // Ben's, so it came from the server.
              version: const Value(3),
            ),
          ),
    );
    final api = HiwiskiApi(tokens: NoTokens(), baseUrl: 'http://hiwiski.test')
      ..dio.httpClientAdapter = _WriteShare();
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
              builder: (context, state) =>
                  const ChecklistScreen(listId: 'chores'),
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
          localSettingsProvider.overrideWithValue(settings!),
          hiwiskiApiProvider.overrideWithValue(api),
          familyRepositoryProvider.overrideWithValue(_Family()),
          sessionAt(signedInAnna),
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
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    });
    await settle(tester);
    await tester.ensureVisible(find.text('Archive list'));
    await tester.pump();
    await tester.tap(find.text('Archive list'));
    await settle(tester);
  }

  Future<DateTime?> archivedAt(WidgetTester tester) async {
    final list = await tester.runAsync(
      () => (db.select(
        db.todoLists,
      )..where((row) => row.id.equals('chores'))).getSingle(),
    );
    return list?.archivedAt;
  }

  testWidgets('it says whose list goes, and Cancel keeps it', (tester) async {
    await open(tester);

    expect(find.text('Archive “Chores” for everyone?'), findsOneWidget);
    expect(find.textContaining('Ben, whose list it is'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(await archivedAt(tester), isNull);
    expect(find.byType(ChecklistScreen), findsOneWidget);
  });

  testWidgets('confirmed, it is archived', (tester) async {
    await open(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Archive list'));
    await settle(tester);

    expect(await archivedAt(tester), isNotNull);
    expect(find.text('Lists'), findsOneWidget);
  });
}

class _Family extends NoFamily {
  @override
  Stream<List<Member>> watchMembers() => .value(const [
    Member(
      id: 'ben',
      username: 'ben',
      displayName: 'Ben',
      isAdmin: false,
      colorToken: .green,
    ),
  ]);
}

/// Anna may write to every list she asks about.
class _WriteShare implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final parts = options.path.split('/');
    if (!options.path.endsWith('/shares')) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    return .fromString(
      jsonEncode({
        'itemType': parts[parts.length - 3],
        'itemId': parts[parts.length - 2],
        'entries': <Object>[],
        'mayEdit': false,
        'myLevel': 'WRITE',
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
