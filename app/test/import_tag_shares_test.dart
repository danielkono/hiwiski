import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/components/import/import_view_model.dart';
import 'package:hiwiski/components/import/view/import_keys.dart';
import 'package:hiwiski/components/import/view/import_sheet.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/domain/transfer/transfer_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **An import asks who its new tags are shared with.** Like every new tag, the
/// ones an import created were the importer's alone: the family saw the imported
/// pages without their tags and could not filter by them.
void main() {
  TransferFile page(String name, {List<String> tags = const []}) => .new(
    '$name.md',
    utf8.encode(
      [
        '---',
        'title: $name',
        if (tags.isNotEmpty) 'tags: [${tags.join(', ')}]',
        '---',
        'Text.',
        '',
      ].join('\n'),
    ),
  );

  test(
    'the new tags get the chosen shares, the ones there keep theirs',
    () async {
      SharedPreferences.setMockInitialValues({});
      final settings = await LocalSettings.open();
      final db = HiwiskiDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final container = ProviderContainer(
        retry: noRetry,
        overrides: [
          databaseProvider.overrideWithValue(db),
          localSettingsProvider.overrideWithValue(settings),
        ],
      );
      addTearDown(container.dispose);
      final tags = container.read(tagRepositoryProvider);
      final house = await tags.createTag('Haus');
      final source = ImportSource([
        page('Kochbuch', tags: ['Haus', 'Kochen']),
      ], place: .wiki);
      final held = container.listen(importViewModelProvider(source), (_, _) {});
      addTearDown(held.close);

      await container
          .read(importViewModelProvider(source).notifier)
          .take(
            tagShares: const [
              WriteShare(
                subjectType: .group,
                subjectId: 'everyone',
                level: .read,
              ),
            ],
          );

      final cooking = (await tags.watchTags().first).singleWhere(
        (tag) => tag.name == 'Kochen',
      );
      final waiting = [
        for (final raw in settings.pendingShares)
          jsonDecode(raw) as Map<String, Object?>,
      ];
      expect(waiting, hasLength(1));
      expect(waiting.single[WireFields.itemType], equals(EntityTypes.tag));
      expect(waiting.single[WireFields.itemId], equals(cooking.id));
      expect(waiting.single[WireFields.itemId], isNot(equals(house)));
    },
  );

  group('the sheet', () {
    late HiwiskiDatabase db;

    setUp(() => db = HiwiskiDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<void> open(WidgetTester tester, ImportSource source) async {
      SharedPreferences.setMockInitialValues({});
      final settings = await tester.runAsync(LocalSettings.open);
      await tester.pumpWidget(
        ProviderScope(
          retry: noRetry,
          overrides: [
            databaseProvider.overrideWithValue(db),
            localSettingsProvider.overrideWithValue(settings!),
            familyRepositoryProvider.overrideWithValue(NoFamily()),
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
                  onPressed: () => showImportSheet(context, source: source),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      addTearDown(() => tester.pumpWidget(const SizedBox()));
      await tester.tap(find.text('open'));
      for (int i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('with tags, it asks who the new ones are shared with', (
      tester,
    ) async {
      await open(
        tester,
        ImportSource([
          page('Kochbuch', tags: ['Kochen']),
        ], place: .wiki),
      );

      expect(find.byKey(ImportKeys.tagShares), findsOneWidget);
      expect(find.text('Share new tags with'), findsOneWidget);
      expect(
        find.textContaining('Tags you already have keep their sharing'),
        findsOneWidget,
      );
    });

    testWidgets('without tags, there is nothing to ask', (tester) async {
      await open(tester, ImportSource([page('Notizen')], place: .wiki));

      expect(find.text('Notizen'), findsOneWidget);
      expect(find.byKey(ImportKeys.tagShares), findsNothing);
    });
  });
}
