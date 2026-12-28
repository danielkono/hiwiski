import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/domain/access/access_rules.dart';
import 'package:hiwiski/domain/wiki/wiki_page.dart';
import 'package:hiwiski/features/wiki/area/wiki_area_view_model.dart';
import 'package:hiwiski/features/wiki/page/view/move_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **Moving a page asks when it shows it to more people.** A private page moved
/// under a shared one takes on its sharing: Anna's diary, moved under the family's
/// page, was shown to the whole family without a word.
void main() {
  const anna = ShareEntry(
    subjectType: .member,
    subjectId: 'anna',
    level: .write,
    source: .owner,
  );
  const everyone = ShareEntry(
    subjectType: .group,
    subjectId: 'everyone',
    level: .write,
    source: .direct,
  );
  const ben = ShareEntry(
    subjectType: .member,
    subjectId: 'ben',
    level: .read,
    source: .direct,
  );
  ShareSheet sheet(String id, List<ShareEntry> entries) => .new(
    itemType: 'WIKI_PAGE',
    itemId: id,
    mayEdit: true,
    entries: entries,
    myLevel: .write,
  );

  group('who a move shows a page to', () {
    test('under a shared page: whoever sees that page', () {
      expect(
        gainedByMove(
          page: sheet('diary', const [anna]),
          parent: sheet('family', const [anna, everyone]),
          me: 'anna',
        ),
        equals(const [everyone]),
      );
    });

    test('nobody who sees it already', () {
      expect(
        gainedByMove(
          page: sheet('diary', [anna, everyone.copyWith(source: .inherited)]),
          parent: sheet('family', const [anna, everyone]),
          me: 'anna',
        ),
        isEmpty,
      );
    });

    test('a page with a share of its own keeps it', () {
      expect(
        gainedByMove(
          page: sheet('diary', const [anna, ben]),
          parent: sheet('family', const [anna, everyone]),
          me: 'anna',
        ),
        isEmpty,
      );
    });

    test('a page not known here: unknown, unless only I see the parent', () {
      expect(
        gainedByMove(
          page: null,
          parent: sheet('family', const [anna, everyone]),
          me: 'anna',
        ),
        isNull,
      );
      expect(
        gainedByMove(
          page: null,
          parent: sheet('notes', const [anna]),
          me: 'anna',
        ),
        isEmpty,
      );
      expect(
        gainedByMove(
          page: sheet('diary', const [anna]),
          parent: null,
          me: 'anna',
        ),
        isNull,
      );
    });
  });

  group('the tree', () {
    late HiwiskiDatabase db;
    late ProviderContainer container;

    Future<void> start(Map<String, List<ShareEntry>> sheets) async {
      SharedPreferences.setMockInitialValues({});
      db = HiwiskiDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _pages(db);
      final api = HiwiskiApi(tokens: NoTokens(), baseUrl: 'http://hiwiski.test')
        ..dio.httpClientAdapter = _Sheets(sheets);
      container = ProviderContainer(
        retry: noRetry,
        overrides: [
          databaseProvider.overrideWithValue(db),
          localSettingsProvider.overrideWithValue(await LocalSettings.open()),
          hiwiskiApiProvider.overrideWithValue(api),
          familyRepositoryProvider.overrideWithValue(_Family()),
          sessionAt(signedInAnna),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        wikiAreaViewModelProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);
      await container.read(wikiAreaViewModelProvider.future);
    }

    Future<String?> parentOfDiary() async =>
        (await container.read(wikiRepositoryProvider).watchPage('diary').first)
            ?.parentId;

    test('a drop that shows the page to more people waits for a yes', () async {
      await start(const {
        'diary': [anna],
        'family': [anna, everyone],
      });
      final area = container.read(wikiAreaViewModelProvider.notifier);

      final asked = await area.drop('diary', 'family', .inside);

      expect(asked.outcome, equals(DropOutcome.wouldShow));
      expect(asked.viewers?.under, equals('Family'));
      expect(asked.viewers?.names, equals(['Everyone']));
      expect(await parentOfDiary(), isNull);

      final moved = await area.drop('diary', 'family', .inside, shown: true);

      expect(moved.outcome, equals(DropOutcome.moved));
      expect(await parentOfDiary(), equals('family'));
    });

    test('a page with a share of its own moves without asking', () async {
      await start(const {
        'diary': [anna, ben],
        'family': [anna, everyone],
      });

      final moved = await container
          .read(wikiAreaViewModelProvider.notifier)
          .drop('diary', 'family', .inside);

      expect(moved.outcome, equals(DropOutcome.moved));
      expect(await parentOfDiary(), equals('family'));
    });
  });

  group('the move sheet', () {
    late HiwiskiDatabase db;

    setUp(() => db = HiwiskiDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<void> settle(WidgetTester tester) async {
      for (int i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<String?> parentOfDiary(WidgetTester tester) async {
      final row = await tester.runAsync(
        () => (db.select(
          db.wikiPages,
        )..where((row) => row.id.equals('diary'))).getSingle(),
      );
      return row?.parentId;
    }

    Future<void> chooseFamily(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final settings = await tester.runAsync(LocalSettings.open);
      await tester.runAsync(() => _pages(db));
      final api = HiwiskiApi(tokens: NoTokens(), baseUrl: 'http://hiwiski.test')
        ..dio.httpClientAdapter = _Sheets(const {
          'diary': [anna],
          'family': [anna, everyone],
        });
      final container = ProviderContainer(
        retry: noRetry,
        overrides: [
          databaseProvider.overrideWithValue(db),
          localSettingsProvider.overrideWithValue(settings!),
          hiwiskiApiProvider.overrideWithValue(api),
          familyRepositoryProvider.overrideWithValue(_Family()),
          sessionAt(signedInAnna),
        ],
      );
      addTearDown(container.dispose);
      final WikiPage? diary = await tester.runAsync<WikiPage?>(
        () => container.read(wikiRepositoryProvider).watchPage('diary').first,
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: HiwiskiTheme.light(),
            localizationsDelegates: L.localizationsDelegates,
            supportedLocales: L.supportedLocales,
            locale: const Locale('en'),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showMoveSheet(context, page: diary!),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await settle(tester);
      });
      await tester.tap(find.text('open'));
      await settle(tester);
      await tester.tap(find.widgetWithText(ListTile, 'Family'));
      await settle(tester);
    }

    testWidgets('it says who will see the page, and Cancel keeps it', (
      tester,
    ) async {
      await chooseFamily(tester);

      expect(find.text('Show “Diary” to more people?'), findsOneWidget);
      expect(
        find.textContaining('Everyone will see it as well'),
        findsOneWidget,
      );

      await tester.tap(find.text('Cancel'));
      await settle(tester);
      expect(await parentOfDiary(tester), isNull);
      // Still open, for another place.
      expect(find.text('Top level'), findsOneWidget);
    });

    testWidgets('confirmed, the page moves', (tester) async {
      await chooseFamily(tester);

      await tester.tap(find.widgetWithText(FilledButton, 'Move'));
      await settle(tester);

      expect(await parentOfDiary(tester), equals('family'));
      expect(find.text('Top level'), findsNothing);
    });
  });
}

/// Anna's two pages, both from the server: her diary and the family's page.
Future<void> _pages(HiwiskiDatabase db) async {
  for (final (id, title) in [('diary', 'Diary'), ('family', 'Family')]) {
    await db
        .into(db.wikiPages)
        .insert(
          WikiPagesCompanion.insert(
            id: id,
            ownerId: 'anna',
            title: Value(title),
            version: const Value(3),
          ),
        );
  }
}

class _Family extends NoFamily {
  @override
  Stream<List<Group>> watchGroups() => .value(const [
    Group(
      id: 'everyone',
      name: 'Everyone',
      position: 0,
      memberIds: ['anna', 'ben'],
    ),
  ]);
}

/// Each page's share sheet as given; anything else is offline.
class _Sheets implements HttpClientAdapter {
  _Sheets(this.sheets);

  final Map<String, List<ShareEntry>> sheets;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final parts = options.path.split('/');
    final entries = options.path.endsWith('/shares')
        ? sheets[parts[parts.length - 2]]
        : null;
    if (entries == null) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    return .fromString(
      jsonEncode({
        'itemType': parts[parts.length - 3],
        'itemId': parts[parts.length - 2],
        'entries': [for (final entry in entries) entry.toJson()],
        'mayEdit': true,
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
