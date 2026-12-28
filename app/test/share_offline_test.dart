import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/components/sharing/view/share_summary_section.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/core/api/hiwiski_failure.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/data/access/access_repository.dart';
import 'package:hiwiski/domain/common/item_ref.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **Offline, "Sharing" says why it is empty in its own words.** It used the
/// history's sentence — "the history is not on the device" under "Sharing".
void main() {
  testWidgets('offline, the share section speaks of the share', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = HiwiskiDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final settings = (await tester.runAsync(LocalSettings.open))!;
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        databaseProvider.overrideWithValue(db),
        localSettingsProvider.overrideWithValue(settings),
        sessionAt(signedInAnna),
        familyRepositoryProvider.overrideWithValue(NoFamily()),
        accessRepositoryProvider.overrideWithValue(_Offline()),
        ...quietSync,
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: HiwiskiTheme.light(),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          locale: const Locale('en'),
          home: const Scaffold(
            body: ShareSummarySection(item: ItemRef.todoList('l1')),
          ),
        ),
      ),
    );
    for (int i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }

    final l = lookupL(const Locale('en'));
    expect(find.text(l.shareOffline), findsOneWidget);
    expect(find.text(l.historyOffline), findsNothing);
  });
}

class _Offline implements AccessRepository {
  @override
  Stream<ShareSheet> watchShareSheet(ItemRef target) =>
      .error(const HiwiskiFailure.network());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
