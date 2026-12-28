import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/features/account/account/account_view_model.dart';
import 'package:hiwiski/features/account/account/view/storage_section.dart';
import 'package:material_ui/material_ui.dart';

/// **"Free up storage" is offered only where there is something to free.** In the
/// browser it stood below the sentence that nothing is stored there, and tapping it
/// did nothing visible.
void main() {
  Future<void> pump(WidgetTester tester, {required bool canFree}) =>
      tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: HiwiskiTheme.light(),
            localizationsDelegates: L.localizationsDelegates,
            supportedLocales: L.supportedLocales,
            locale: const Locale('en'),
            home: Scaffold(
              body: StorageSection(
                state: AccountState(
                  member: null,
                  isAdmin: false,
                  myGroups: const [],
                  serverAddress: null,
                  theme: .system,
                  pending: 0,
                  storage: (data: 1024, images: 2048),
                  canFreeStorage: canFree,
                ),
              ),
            ),
          ),
        ),
      );

  testWidgets('a device that keeps images offers to free them', (tester) async {
    await pump(tester, canFree: true);
    expect(find.text('Free up storage'), findsOneWidget);
  });

  testWidgets('one that keeps none does not', (tester) async {
    await pump(tester, canFree: false);
    expect(find.text('Free up storage'), findsNothing);
  });
}
