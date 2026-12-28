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
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/domain/calendar/calendar_items.dart';
import 'package:hiwiski/features/calendar/manage_calendars/view/calendar_sheets.dart';
import 'package:hiwiski/features/calendar/view/calendar_keys.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **A calendar link takes a shared calendar only when its owner lets members publish
/// it.** Chosen anyway, a shared calendar delivered nothing, without a word; and its
/// owner never learnt who published it.
void main() {
  late HiwiskiDatabase db;
  late _Server server;

  setUp(() {
    db = HiwiskiDatabase(NativeDatabase.memory());
    server = _Server();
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

  Future<void> calendar(
    String id, {
    required String owner,
    bool publishable = false,
  }) => db
      .into(db.calendars)
      .insert(
        CalendarsCompanion.insert(
          id: id,
          ownerId: owner,
          name: Value('${id[0].toUpperCase()}${id.substring(1)}'),
          publishable: Value(publishable),
          // From the server.
          version: const Value(3),
        ),
      );

  /// Anna's family calendar, and two of Ben's she sees: one he lets members publish.
  Future<void> open(
    WidgetTester tester,
    Future<void> Function(BuildContext context) sheet,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await tester.runAsync(LocalSettings.open);
    await tester.runAsync(() async {
      await calendar('family', owner: 'anna', publishable: true);
      await calendar('school', owner: 'ben');
      await calendar('football', owner: 'ben', publishable: true);
    });
    final api = HiwiskiApi(tokens: NoTokens(), baseUrl: 'http://hiwiski.test')
      ..dio.httpClientAdapter = server;
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: noRetry,
        overrides: [
          databaseProvider.overrideWithValue(db),
          localSettingsProvider.overrideWithValue(settings!),
          deviceTimeZoneProvider.overrideWithValue('Europe/Berlin'),
          hiwiskiApiProvider.overrideWithValue(api),
          familyRepositoryProvider.overrideWithValue(_Family()),
          sessionAt(signedInAnna),
        ],
        child: MaterialApp(
          theme: HiwiskiTheme.light(),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => sheet(context),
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
    await settle(tester);
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  testWidgets('"Create link" greys out a calendar only its owner may publish', (
    tester,
  ) async {
    await open(tester, showFeedSheet);

    ValueChanged<bool>? choice(String id) => tester
        .widget<FilterChip>(find.byKey(CalendarKeys.feedChoice(id)))
        .onSelected;
    expect(choice('family'), isNotNull, reason: 'her own');
    expect(choice('football'), isNotNull, reason: 'Ben lets members');
    expect(choice('school'), isNull, reason: 'only Ben may');
    expect(
      find.text('“School” can only be shared as a link by Ben.'),
      findsOneWidget,
    );
    expect(find.textContaining('“Football”'), findsNothing);
  });

  const family = Calendar(
    id: 'family',
    ownerId: 'anna',
    version: 3,
    name: 'Family',
    colorToken: ColorTokens.blue,
    kind: 'LOCAL',
    position: 0,
    tags: '',
    publishable: true,
  );

  testWidgets('its owner sees who publishes it and takes it out', (
    tester,
  ) async {
    await open(
      tester,
      (context) =>
          showCalendarSheet(context, calendar: family, deletable: true),
    );

    expect(find.text('Grandma'), findsOneWidget);
    expect(find.text('by Ben'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(CalendarKeys.publishedRemove('grandma')),
    );
    await tester.tap(find.byKey(CalendarKeys.publishedRemove('grandma')));
    await settle(tester);

    expect(server.removed, equals(['family/grandma']));
    expect(find.text('Grandma'), findsNothing);
    expect(find.text("No other member's link has it."), findsOneWidget);
  });

  testWidgets('its owner switches publishing off', (tester) async {
    await open(
      tester,
      (context) =>
          showCalendarSheet(context, calendar: family, deletable: true),
    );

    await tester.ensureVisible(find.byKey(CalendarKeys.calendarPublishable));
    await tester.tap(find.byKey(CalendarKeys.calendarPublishable));
    await tester.pump();
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await settle(tester);

    final row = await tester.runAsync(
      () => (db.select(
        db.calendars,
      )..where((row) => row.id.equals('family'))).getSingle(),
    );
    expect(row?.publishable, isFalse);
    final sent = await tester.runAsync(
      () => db.select(db.outboxEntries).getSingle(),
    );
    expect(
      jsonDecode(sent!.fields),
      containsPair(WireFields.publishable, false),
    );
  });

  testWidgets('whoever does not own it is not asked', (tester) async {
    await open(
      tester,
      (context) => showCalendarSheet(
        context,
        calendar: const Calendar(
          id: 'school',
          ownerId: 'ben',
          version: 3,
          name: 'School',
          colorToken: ColorTokens.blue,
          kind: 'LOCAL',
          position: 0,
          tags: '',
        ),
      ),
    );

    expect(find.byKey(CalendarKeys.calendarPublishable), findsNothing);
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

/// Ben's link "Grandma" publishes the family calendar until Anna takes it out;
/// anything else is offline.
class _Server implements HttpClientAdapter {
  final removed = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    const links = '/api/v1/calendars/family/links';
    if (path.endsWith(links) && options.method == 'GET') {
      return .fromString(
        jsonEncode({
          'links': [
            if (removed.isEmpty)
              {'feedId': 'grandma', 'ownerId': 'ben', 'name': 'Grandma'},
          ],
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (path.contains('$links/') && options.method == 'DELETE') {
      removed.add(path.split('/calendars/').last.replaceFirst('/links', ''));
      return .fromString('', 204);
    }
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'offline',
    );
  }

  @override
  void close({bool force = false}) {}
}
