import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/core/api/hiwiski_failure.dart';
import 'package:hiwiski/core/common/app_log.dart';
import 'package:hiwiski/core/common/log_record.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/app_log_recorder.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/storage/log_files.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/core/ui/app_log_scope.dart';
import 'package:hiwiski/core/ui/notice_bar.dart';
import 'package:hiwiski/features/account/app_log/view/app_log_screen.dart';
import 'package:hiwiski/features/account/app_log_entries/app_log_entries_view_model.dart';
import 'package:hiwiski/features/account/app_log_entries/view/app_log_entries_screen.dart';
import 'package:hiwiski/features/account/view/account_keys.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **Account → App log**: off until switched on, then it records; its entries are
/// what an export holds; an error on screen leads to its entry.
void main() {
  late LocalSettings settings;
  late MemoryLogFiles files;
  late AppLogRecorder recorder;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await LocalSettings.open();
    files = MemoryLogFiles();
    recorder = AppLogRecorder(
      files: files,
      engine: .app,
      settings: settings.appLog,
      header: const {'version': '2026.1.16'},
    );
    AppLog.attach(recorder);
  });
  tearDown(() => AppLog.attach(null));

  Future<ProviderContainer> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        ...quietSync,
        sessionAt(signedInAnna),
        localSettingsProvider.overrideWithValue(settings),
        appLogRecorderProvider.overrideWithValue(recorder),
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
          home: Scaffold(body: screen),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('switched on, it records from then on and keeps the choice', (
    tester,
  ) async {
    await pump(tester, const AppLogScreen());
    expect(settings.appLog.enabled, isFalse);

    await tester.tap(find.byKey(AccountKeys.appLogRecord));
    await tester.pumpAndSettle();
    AppLog.action('page.opened', {'route': '/tasks'});

    expect(settings.appLog.enabled, isTrue);
    final entries = await recorder.read();
    expect(
      entries.map((e) => e.event),
      equals(['app.start', 'app_log.settings', 'page.opened']),
    );
  });

  testWidgets('a kind switched off is not recorded any more', (tester) async {
    await recorder.apply(const AppLogSettings(enabled: true));
    await pump(tester, const AppLogScreen());

    await tester.tap(find.byKey(AccountKeys.appLogKind(LogKind.action.name)));
    await tester.pumpAndSettle();

    expect(settings.appLog.kinds, isNot(contains(LogKind.action)));
    expect(AppLog.records(.action), isFalse);
    expect(AppLog.records(.error), isTrue);
  });

  testWidgets('the reach chosen is kept on the device', (tester) async {
    await pump(tester, const AppLogScreen());

    await tester.tap(find.text('6 h'));
    await tester.pumpAndSettle();

    expect(settings.appLog.retention, equals(const Duration(hours: 6)));
  });

  testWidgets('delete asks first, then the log begins anew', (tester) async {
    await recorder.apply(const AppLogSettings(enabled: true));
    AppLog.sync('sync.done');
    await recorder.flush();
    await pump(tester, const AppLogScreen());

    await tester.tap(find.byKey(AccountKeys.appLogDelete));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(AccountKeys.appLogDeleteConfirm));
    await tester.pumpAndSettle();

    // Nothing from before; still recording, it begins with what the app is.
    final entries = await recorder.read();
    expect(entries.map((entry) => entry.event), equals(['app.start']));
    expect(find.text('App log deleted.'), findsOneWidget);
  });

  testWidgets(
    'the entries show newest first, the one asked for marked, and export '
    'exactly them',
    (tester) async {
      await recorder.apply(const AppLogSettings(enabled: true));
      AppLog.sync('sync.started');
      final reference = AppLog.error('provider failed', StateError('locked'));
      AppLog.sync('sync.done');
      await recorder.flush();

      final container = await pump(
        tester,
        AppLogEntriesScreen(reference: reference),
      );
      final state = await container.read(appLogEntriesViewModelProvider.future);
      expect(
        state.entries.map((e) => e.event),
        equals(['sync.done', 'provider failed', 'sync.started', 'app.start']),
      );
      expect(find.byKey(AccountKeys.appLogMarked), findsOneWidget);
      expect(find.textContaining('Reference $reference'), findsOneWidget);

      final file = await container
          .read(appLogEntriesViewModelProvider.notifier)
          .export();
      expect(file.name, endsWith('.jsonl'));
      expect(
        const LineSplitter().convert(utf8.decode(file.bytes)),
        equals([for (final entry in state.entries.reversed) entry.line]),
      );
    },
  );

  testWidgets('switched off, the entries say so', (tester) async {
    await pump(tester, const AppLogEntriesScreen());

    expect(find.text('No entries yet.'), findsOneWidget);
    expect(find.textContaining('The app log is off.'), findsOneWidget);
  });

  // The cap took the oldest entries without a word, and the log reached back far
  // less than the reach chosen.
  testWidgets('trimmed by its cap, the entries say up to when', (tester) async {
    await recorder.apply(const AppLogSettings(enabled: true));
    final now = DateTime.now().toUtc();
    await files.append(
      'app-0',
      '${jsonEncode({
        LogFormat.versionKey: LogFormat.version,
        LogFormat.timeKey: now.toIso8601String(),
        LogFormat.kindKey: 'app',
        LogFormat.eventKey: LogFormat.trimmedEvent,
        LogFormat.engineKey: 'app',
        LogFormat.startKey: 'earlier',
        LogFormat.seqKey: 1,
        LogFormat.fieldsKey: {LogFormat.trimmedUntilKey: now.toIso8601String()},
      })}\n',
    );
    await pump(tester, const AppLogEntriesScreen());

    expect(
      find.textContaining('To make room, the entries up to'),
      findsOneWidget,
    );
  });

  testWidgets('an error of the device leads to its entry', (tester) async {
    await recorder.apply(const AppLogSettings(enabled: true));
    final error = StateError('locked');
    final reference = AppLog.error('provider failed', error);
    String? opened;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: L.localizationsDelegates,
        supportedLocales: L.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: AppLogScope(
            onOpen: (value) => opened = value,
            child: Builder(
              builder: (context) => NoticeBar.failure(context, error: error),
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('Reference $reference'), findsOneWidget);
    await tester.tap(find.text('Details'));
    expect(opened, equals(reference));
  });

  testWidgets("the server's errors lead nowhere: the log has nothing on them", (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: L.localizationsDelegates,
        supportedLocales: L.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: AppLogScope(
            onOpen: (_) {},
            child: Builder(
              builder: (context) => NoticeBar.failure(
                context,
                error: const HiwiskiFailure(
                  code: FailureCodes.serverError,
                  correlationId: 'c0ffee',
                  status: 500,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Details'), findsNothing);
  });
}
