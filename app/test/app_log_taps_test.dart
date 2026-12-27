import 'dart:async';

import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hiwiski/app/app_log.dart';
import 'package:hiwiski/app/app_log_taps.dart';
import 'package:hiwiski/core/api/hiwiski_failure.dart';
import 'package:hiwiski/core/common/app_log.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/collected_log.dart';

/// **What the member did is in the app log, all over the app** — every tap by the
/// control it hit, every command by its name, every setting that changed — and
/// never what any of it says.
void main() {
  late CollectedLog sink;

  setUp(() {
    sink = CollectedLog();
    AppLog.attach(sink);
  });
  tearDown(() => AppLog.attach(null));

  group('taps', () {
    late AppLogTaps taps;

    setUp(() => taps = AppLogTaps()..start());
    tearDown(() => taps.stop());

    Future<void> show(WidgetTester tester, Widget body) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ListView(children: [body])),
      ),
    );

    testWidgets('a tap names the control and its key, not its text', (
      tester,
    ) async {
      await show(
        tester,
        TextButton(
          key: const ValueKey('list-share'),
          onPressed: () {},
          child: const Text('Share “Groceries”'),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('list-share')));

      expect(sink.events.single.event, equals('ui.tap'));
      expect(
        sink.events.single.fields,
        equals({'widget': 'TextButton', 'key': 'list-share'}),
      );
      expect('${sink.events.single.fields}', isNot(contains('Groceries')));
    });

    testWidgets('a switch in a row is the row', (tester) async {
      bool on = false;
      await show(
        tester,
        StatefulBuilder(
          builder: (context, setState) => SwitchListTile(
            key: const ValueKey('done-last'),
            value: on,
            onChanged: (value) => setState(() => on = value),
            title: const Text('Ticked-off rows at the bottom'),
          ),
        ),
      );

      await tester.tap(find.text('Ticked-off rows at the bottom'));

      expect(
        sink.events.single.fields,
        equals({'widget': 'SwitchListTile', 'key': 'done-last'}),
      );
    });

    testWidgets('a key that may be a title, or a hash of one, is left out', (
      tester,
    ) async {
      await show(
        tester,
        Column(
          children: [
            IconButton(
              key: const ValueKey('Milk and honey'),
              onPressed: () {},
              icon: const SizedBox.square(dimension: 24),
            ),
            // As a text with links is keyed: by a hash over the links' titles.
            KeyedSubtree(
              key: ValueKey(Object.hashAll(['Groceries', 'Garden'])),
              child: TextButton(onPressed: () {}, child: const Text('Garden')),
            ),
          ],
        ),
      );

      await tester.tap(find.byType(IconButton));
      await tester.tap(find.byType(TextButton));

      expect(
        [for (final event in sink.events) event.fields],
        equals([
          {'widget': 'IconButton'},
          {'widget': 'TextButton'},
        ]),
      );
    });

    testWidgets('a held press says how long, a text alone is nothing', (
      tester,
    ) async {
      await show(
        tester,
        Column(
          children: [
            const Text('Clean windows'),
            GestureDetector(
              key: const ValueKey('delete-todo-0198'),
              behavior: .opaque,
              onLongPress: () {},
              child: const SizedBox.square(dimension: 48),
            ),
          ],
        ),
      );

      await tester.tap(find.text('Clean windows'));
      expect(sink.events, isEmpty);

      final press = await tester.createGesture();
      await press.down(
        tester.getCenter(find.byKey(const ValueKey('delete-todo-0198'))),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await press.up(timeStamp: const Duration(milliseconds: 400));

      expect(sink.events.single.event, equals('ui.hold'));
      expect(
        sink.events.single.fields,
        equals({
          'widget': 'GestureDetector',
          'key': 'delete-todo-0198',
          'ms': 400,
        }),
      );
    });

    testWidgets('a scroll is no tap', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                for (int i = 0; i < 40; i++)
                  ListTile(title: Text('Row $i'), onTap: () {}),
              ],
            ),
          ),
        ),
      );

      await tester.drag(find.text('Row 3'), const Offset(0, -300));

      expect(sink.events, isEmpty);
    });

    testWidgets('in a dialog, the dialog’s button — not the page below', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  key: const ValueKey('open'),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      actions: [
                        TextButton(
                          key: const ValueKey('dialog-ok'),
                          onPressed: () => Navigator.pop(context),
                          child: const Text('OK'),
                        ),
                      ],
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      sink.events.clear();

      await tester.tap(find.text('OK'));

      expect(
        sink.events.single.fields,
        equals({'widget': 'TextButton', 'key': 'dialog-ok'}),
      );
      await tester.pumpAndSettle();
    });

    testWidgets('“Undo” is the note’s action', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('“Milk” deleted'),
                    action: SnackBarAction(label: 'Undo', onPressed: () {}),
                  ),
                ),
                child: const Text('Delete'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      sink.events.clear();

      await tester.tap(find.text('Undo'));

      expect(sink.events.single.fields, equals({'widget': 'SnackBarAction'}));
      await tester.pumpAndSettle();
    });

    testWidgets('a menu’s item, shown above the page through a portal', (
      tester,
    ) async {
      await show(
        tester,
        MenuAnchor(
          menuChildren: [
            MenuItemButton(
              key: const ValueKey('sort-by-name'),
              onPressed: () {},
              child: const Text('By name'),
            ),
          ],
          builder: (context, controller, child) =>
              TextButton(onPressed: controller.open, child: const Text('Sort')),
        ),
      );
      await tester.tap(find.text('Sort'));
      await tester.pumpAndSettle();
      sink.events.clear();

      await tester.tap(find.text('By name'));

      expect(
        sink.events.single.fields,
        equals({'widget': 'MenuItemButton', 'key': 'sort-by-name'}),
      );
      await tester.pumpAndSettle();
    });

    testWidgets('the navigation’s place, not the ink inside it', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: NavigationBar(
              destinations: const [
                NavigationDestination(icon: Icon(Icons.home), label: 'Start'),
                NavigationDestination(icon: Icon(Icons.list), label: 'Tasks'),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Tasks'));

      expect(
        sink.events.single.fields,
        equals({'widget': 'NavigationDestination'}),
      );
    });

    testWidgets('the rail beside the content on a wider screen', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            // On its own, as beside the content: the rail as tall as the screen.
            body: NavigationRail(
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              leading: IconButton(
                key: const ValueKey('search'),
                icon: const Icon(Icons.search),
                onPressed: () {},
              ),
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.home),
                  label: Text('Start'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.list),
                  label: Text('Tasks'),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.list));
      await tester.tap(find.byIcon(Icons.search));

      expect(
        [for (final event in sink.events) event.fields],
        equals([
          {'widget': 'NavigationRail'},
          // A button of its own beside the destinations stays itself.
          {'widget': 'IconButton', 'key': 'search'},
        ]),
      );
    });

    testWidgets('nothing is followed while actions are not recorded', (
      tester,
    ) async {
      sink.recording = false;
      await show(
        tester,
        TextButton(onPressed: () {}, child: const Text('Share')),
      );

      await tester.tap(find.text('Share'));

      expect(sink.events, isEmpty);
    });
  });

  group('commands', () {
    late AppLogCommands commands;
    late ProviderContainer container;

    setUp(() {
      commands = AppLogCommands();
      container = ProviderContainer(observers: [commands]);
    });
    tearDown(() => container.dispose());

    test('started and done, by the mutation’s label', () async {
      final create = Mutation<String>(label: 'createList');
      container.listen(create, (_, _) {});

      await create.run(container, (transaction) async => 'list-1');

      expect([
        for (final event in sink.events) event.event,
      ], equals(['command.started', 'command.done']));
      expect(sink.events.last.fields['command'], equals('createList'));
      expect(sink.events.last.fields['ms'], isA<int>());
    });

    test('a failure is an error with a reference; offline a warning', () async {
      final broken = Mutation<void>(label: 'importIcs');
      final away = Mutation<void>(label: 'createFeed');
      container
        ..listen(broken, (_, _) {})
        ..listen(away, (_, _) {});

      await expectLater(
        broken.run(container, (_) async => throw StateError('no file')),
        throwsStateError,
      );
      await expectLater(
        away.run(container, (_) async => throw const HiwiskiFailure.network()),
        throwsA(isA<HiwiskiFailure>()),
      );

      final failures = [
        for (final event in sink.events)
          if (event.kind != .action) event,
      ];
      expect(
        [for (final event in failures) (event.kind, event.fields['command'])],
        equals([(LogKind.error, 'importIcs'), (LogKind.warning, 'createFeed')]),
      );
      expect(failures.first.reference, isNotNull);
    });

    // A setup code typed wrong is the server's answer to what was asked: among the
    // errors, it hid those of the app.
    test('one the server refused is a warning', () async {
      final setup = Mutation<void>(label: 'setupCode');
      container.listen(setup, (_, _) {});

      await expectLater(
        setup.run(
          container,
          (_) async => throw const HiwiskiFailure(
            code: 'setup.code_invalid',
            status: 400,
          ),
        ),
        throwsA(isA<HiwiskiFailure>()),
      );

      final failure = sink.events.last;
      expect(failure.kind, equals(LogKind.warning));
      expect(failure.event, equals('command refused'));
      expect(failure.fields['command'], equals('setupCode'));
    });

    test('one reset while it runs leaves nothing behind', () async {
      final slow = Mutation<void>(label: 'restoreBackup');
      container.listen(slow, (_, _) {});
      final done = Completer<void>();

      final running = slow.run(container, (_) => done.future);
      expect(commands.running, equals(1));
      slow.reset(container);
      done.complete();
      await running;

      expect(commands.running, equals(0));
    });
  });

  group('dialogs', () {
    // The areas live in a shell with a navigator of its own, where menus and sheets
    // open by default: the router's observers have to see them there too.
    testWidgets('a sheet and a menu opened on an area page are named', (
      tester,
    ) async {
      final router = GoRouter(
        observers: [AppLogPopups()],
        routes: [
          ShellRoute(
            builder: (context, state, child) => Scaffold(body: child),
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => Column(
                  children: [
                    Builder(
                      builder: (context) => TextButton(
                        onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          builder: (context) => const Text('sheet'),
                        ),
                        child: const Text('open sheet'),
                      ),
                    ),
                    PopupMenuButton<int>(
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 1, child: Text('entry')),
                      ],
                      child: const Text('open menu'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));

      await tester.tap(find.text('open sheet'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tester.tap(find.text('open menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('entry'));
      await tester.pumpAndSettle();

      final dialogs = [
        for (final event in sink.events)
          if (event.event.startsWith('dialog.'))
            (event.event, '${event.fields['type']}'.split('<').first),
      ];
      expect(
        dialogs,
        equals([
          ('dialog.opened', 'ModalBottomSheetRoute'),
          ('dialog.closed', 'ModalBottomSheetRoute'),
          ('dialog.opened', '_PopupMenuRoute'),
          ('dialog.closed', '_PopupMenuRoute'),
        ]),
      );
    });
  });

  group('settings', () {
    late LocalSettings settings;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = await LocalSettings.open();
    });

    test('a switch by its name and value, once it changes', () async {
      await settings.setDoneLast(false);
      await settings.setDoneLast(false);

      expect(sink.events.single.event, equals('setting.saved'));
      expect(
        sink.events.single.fields,
        equals({'setting': 'todo.done_last', 'value': false}),
      );
    });

    test('a text by its name only', () async {
      await settings.setServerAddress('https://nas.berger.example');
      await settings.setServerAddress(null);

      expect(
        [for (final event in sink.events) event.fields],
        equals([
          {'setting': 'server.address'},
          {'setting': 'server.address'},
        ]),
      );
    });

    // Written after almost every sync, the list of pictures alone was a "setting
    // changed" each time.
    test('what the app keeps for itself is no setting', () async {
      await settings.setImageList('{"asOf":"2026-12-26T21:52:00.000Z"}');
      await settings.setImageList('{"asOf":"2026-12-26T21:53:00.000Z"}');
      await settings.setShareSheets({'TODO_LIST/0198': '{}'});
      await settings.setTagUses(['garden']);
      await settings.setOfflineNoticeDismissed(true);
      await settings.clearMemberData();

      expect(sink.events, isEmpty);
    });
  });
}
