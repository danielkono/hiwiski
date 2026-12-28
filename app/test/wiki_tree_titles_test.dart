import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/features/wiki/area/view/wiki_area_screen.dart';
import 'package:hiwiski/features/wiki/view/wiki_keys.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **A page deep in the tree keeps enough of its title to be told apart.** On a
/// tablet, sixty imported pages two levels down all read "Anleitun…".
void main() {
  testWidgets('a long title takes a second line', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await LocalSettings.open();
    final db = HiwiskiDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    tester.view.physicalSize = const Size(832, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        databaseProvider.overrideWithValue(db),
        localSettingsProvider.overrideWithValue(settings),
        deviceTimeZoneProvider.overrideWithValue('Europe/Berlin'),
        sessionAt(signedInAnna),
      ],
    );
    addTearDown(container.dispose);
    // Every glyph of the test font is a square: two short words, one per line.
    const title = 'Kran 01';
    await tester.runAsync(() async {
      final wiki = container.read(wikiRepositoryProvider);
      final top = await wiki.createPage(title: 'Lego');
      final middle = await wiki.createPage(title: 'Sets', parentId: top);
      await wiki.createPage(title: title, parentId: middle);
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: HiwiskiTheme.light(),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          locale: const Locale('en'),
          home: const WikiAreaScreen(),
        ),
      ),
    );
    Future<void> waitFor(Finder finder) async {
      for (int i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 1));
      }
    }

    final expandAll = find.byKey(WikiKeys.treeToggleAll);
    await waitFor(expandAll);
    await tester.tap(expandAll);
    final row = find.text(title);
    await waitFor(row);
    expect(row, findsOneWidget);
    final paragraph = tester.renderObject<RenderParagraph>(row);
    expect(paragraph.didExceedMaxLines, isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });
}
