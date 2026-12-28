import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/features/wiki/area/view/wiki_area_screen.dart';
import 'package:hiwiski/features/wiki/view/wiki_keys.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **A pinboard is offered only where the server can keep it.** A server older than
/// pinboards refused every element placed on one, with a raw code, and what was
/// placed stayed on the device alone.
void main() {
  Future<void> newPage(WidgetTester tester, {required String server}) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await LocalSettings.open();
    final db = HiwiskiDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        databaseProvider.overrideWithValue(db),
        localSettingsProvider.overrideWithValue(settings),
        deviceTimeZoneProvider.overrideWithValue('Europe/Berlin'),
        sessionAt(
          signedInAnna.copyWith(
            handshake: Handshake(
              apiVersion: 'v1',
              serverVersion: server,
              minClientVersion: '2026.1.0',
              setupCompleted: true,
              cleartext: false,
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.runAsync(
      () => container
          .read(wikiRepositoryProvider)
          .createPage(title: 'Packing list'),
    );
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
    final button = find.byKey(WikiKeys.newPage);
    for (int i = 0; i < 100 && button.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('a server older than pinboards is not offered one', (
    tester,
  ) async {
    await newPage(tester, server: '2026.1.15');
    expect(find.text('Recipe collection'), findsOneWidget);
    expect(find.text('Pinboard'), findsNothing);
  });

  testWidgets('a server that has them is, its release candidates too', (
    tester,
  ) async {
    await newPage(tester, server: '2026.1.16-rc.5');
    expect(find.text('Pinboard'), findsOneWidget);
  });
}
