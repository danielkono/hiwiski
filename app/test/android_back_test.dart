import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/router.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/core/ui/auth_scaffold.dart';
import 'package:hiwiski/domain/session/session_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **Android's back leaves the app from the start page only.** The areas are gone to,
/// not pushed: from the tasks, the account opened by the avatar, then the family
/// page — back, back, and the app was closed.
void main() {
  Future<GoRouter> app(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final settings = await LocalSettings.open();
    final db = HiwiskiDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionFrom(_session),
          databaseProvider.overrideWithValue(db),
          localSettingsProvider.overrideWithValue(settings),
          deviceTimeZoneProvider.overrideWithValue('Europe/Berlin'),
        ],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp.router(
            theme: HiwiskiTheme.light(),
            localizationsDelegates: L.localizationsDelegates,
            supportedLocales: L.supportedLocales,
            locale: const Locale('en'),
            routerConfig: ref.watch(routerProvider),
          ),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    return container.read(routerProvider);
  }

  // Not pumpAndSettle: the screens keep a progress indicator turning.
  Future<void> settle(WidgetTester tester) async {
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Android's back button, as the system sends it. Whether the app took it.
  Future<bool> back(WidgetTester tester) async {
    final handled = await tester.binding.handlePopRoute();
    await settle(tester);
    return handled;
  }

  testWidgets('back goes up, then to the start page, and leaves from there', (
    tester,
  ) async {
    final router = await app(tester);
    await settle(tester);
    router.go('/tasks');
    await settle(tester);
    router.go('/account/family');
    await settle(tester);

    expect(await back(tester), isTrue);
    expect(router.state.uri.path, equals('/account'));

    expect(await back(tester), isTrue);
    expect(router.state.uri.path, equals('/'));

    expect(await back(tester), isFalse, reason: 'the start page leaves');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }, variant: const TargetPlatformVariant({.android}));

  // The screens before sign-in are gone to as well: back closed the app where their
  // arrow led on — from the setup wizard to the address, from an invitation to the
  // sign-in.
  testWidgets('before sign-in, back is the arrow — after a dialog over it', (
    tester,
  ) async {
    int arrow = 0;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => AuthScaffold(
            onBack: () => arrow++,
            children: [
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (context) => const Text('Dialog'),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Dialog'), findsNothing);
    expect(arrow, equals(0));

    expect(await tester.binding.handlePopRoute(), isTrue);
    expect(arrow, equals(1));
  }, variant: const TargetPlatformVariant({.android}));
}

const _session = SessionState(
  stage: .signedIn,
  serverAddress: 'http://hiwiski.test',
);
