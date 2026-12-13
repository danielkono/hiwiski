import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/core/api/hiwiski_failure.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/routing/board_pinboard.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/sync/local_writes.dart';
import 'package:hiwiski/core/sync/outbox.dart';
import 'package:hiwiski/core/sync/sync_engine.dart';
import 'package:hiwiski/core/sync/tile_mirror.dart';
import 'package:hiwiski/core/theme/hiwiski_symbols.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/data/board/kiosk_repository.dart';
import 'package:hiwiski/domain/board/board_items.dart';
import 'package:hiwiski/domain/common/item_ref.dart';
import 'package:hiwiski/domain/todo/kanban.dart';
import 'package:hiwiski/features/todo/view/todo_keys.dart';
import 'package:hiwiski/features/board/kiosk/view/kiosk_screen.dart';
import 'package:hiwiski/features/board/start/view/start_screen.dart';
import 'package:hiwiski/features/board/start_setup/view/start_setup_screen.dart';
import 'package:hiwiski/features/board/view/board_keys.dart';
import 'package:hiwiski/features/wiki/pinboard/view/pinboard_area_screen.dart';
import 'package:hiwiski/features/wiki/pinboard/view/pinboard_camera.dart';
import 'package:hiwiski/features/wiki/pinboard/view/pinboard_keys.dart';
import 'package:hiwiski/features/wiki/pinboard/view/pinboard_on_board.dart';
import 'package:hiwiski/features/wiki/view/pinboard/pinboard_link.dart';
import 'package:hiwiski/features/wiki/view/pinboard/pinboard_note.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// A pinboard shown on a board — the start page, the wall tablet — instead of its
/// tiles: opened with the whole map in view, moved around, its lists ticked off, and
/// nothing on it edited or opened.
void main() {
  late HiwiskiDatabase db;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = HiwiskiDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      retry: noRetry,
      overrides: [
        databaseProvider.overrideWithValue(db),
        localSettingsProvider.overrideWithValue(await LocalSettings.open()),
        deviceTimeZoneProvider.overrideWithValue('Europe/Berlin'),
        sessionAt(signedInAnna),
        familyRepositoryProvider.overrideWithValue(NoFamily()),
        ...quietSync,
        localWritesProvider.overrideWith(
          (ref) => LocalWrites(db: db, outbox: Outbox(db), sync: _NoSync()),
        ),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> show(
    WidgetTester tester,
    Widget body, {
    Size size = const Size(1000, 800),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _app(Scaffold(body: body)),
      ),
    );
    await settle(tester);
  }

  /// A pinboard with a task list on it, a note with a box, and a word far off.
  Future<({String page, String list, String task, String note})> seed(
    WidgetTester tester,
  ) async => (await tester.runAsync(() async {
    final page = await container
        .read(wikiRepositoryProvider)
        .createPage(title: 'Küche', kind: PageKinds.pinboard);
    final todos = container.read(todoRepositoryProvider);
    final list = await todos.createList(
      name: 'Einkauf',
      kind: ListKinds.standard,
    );
    final task = await todos.createTodo(listId: list, title: 'Milch');
    final maps = container.read(pinboardRepositoryProvider);
    await maps.addNode(
      pageId: page,
      kind: PinboardKinds.link,
      x: 0,
      y: 0,
      width: 320,
      height: 260,
      look: {
        WireFields.target: 'hiwiski://todo_list/$list',
        WireFields.linkView: PinboardLinkViews.content,
      },
    );
    final note = await maps.addNode(
      pageId: page,
      kind: PinboardKinds.note,
      x: 400,
      y: 0,
      width: 240,
      height: 160,
      text: '- [ ] Blumen gießen',
    );
    await maps.addNode(
      pageId: page,
      kind: PinboardKinds.plain,
      x: 1800,
      y: 1400,
      width: 160,
      height: 40,
      text: 'Fern',
    );
    return (page: page, list: list, task: task, note: note);
  }))!;

  Finder inLink(Finder finder) =>
      find.descendant(of: find.byType(PinboardLinkContent), matching: finder);
  Finder inNote(Finder finder) =>
      find.descendant(of: find.byType(PinboardNote), matching: finder);

  testWidgets('on the start page it is read as on the pinboard itself', (
    tester,
  ) async {
    final seeded = await seed(tester);
    await show(tester, BoardPinboard(pageId: seeded.page));

    expect(find.byKey(PinboardKeys.boardFit), findsOneWidget);
    expect(inLink(find.text('Milch')), findsOneWidget);

    await tester.tap(inLink(find.byIcon(HiwiskiSymbols.checkBoxOutlineBlank)));
    await settle(tester);
    final task = await tester.runAsync(
      () => (db.select(
        db.todos,
      )..where((row) => row.id.equals(seeded.task))).getSingle(),
    );
    expect(task!.status, equals(TodoStatuses.done));

    // A note's box ticks, as where the pinboard itself is read.
    await tester.tap(inNote(find.byIcon(HiwiskiSymbols.checkBoxOutlineBlank)));
    await settle(tester);
    final note = await tester.runAsync(
      () => (db.select(
        db.pinboardNodes,
      )..where((row) => row.id.equals(seeded.note))).getSingle(),
    );
    expect(note!.body, equals('- [x] Blumen gießen'));

    // A task opens its preview.
    await tester.tap(inLink(find.text('Milch')));
    await settle(tester);
    expect(
      find.byType(BottomSheet).evaluate().isNotEmpty ||
          find.byType(Dialog).evaluate().isNotEmpty,
      isTrue,
    );
  });

  for (final (name, size, platform, element) in [
    (
      'wide',
      const Size(1000, 800),
      TargetPlatform.android,
      const Size(900, 600),
    ),
    (
      'phone',
      const Size(390, 844),
      TargetPlatform.android,
      const Size(900, 600),
    ),
    ('iPhone', const Size(390, 844), TargetPlatform.iOS, const Size(900, 600)),
    // Lower than the board it shows: its content scrolls within the element.
    (
      'iPhone, low element',
      const Size(393, 852),
      TargetPlatform.iOS,
      const Size(939, 443),
    ),
    (
      'tablet, low element',
      const Size(1180, 820),
      TargetPlatform.iOS,
      const Size(939, 443),
    ),
  ]) {
    testWidgets('a card moves on a board again and again ($name)', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      const todo = KanbanColumn(id: 'c-todo', name: 'To do');
      const doing = KanbanColumn(id: 'c-doing', name: 'Doing');
      const done = KanbanColumn(id: 'c-done', name: 'Done', done: true);
      final ids = (await tester.runAsync(() async {
        final page = await container
            .read(wikiRepositoryProvider)
            .createPage(title: 'Plan', kind: PageKinds.pinboard);
        final todos = container.read(todoRepositoryProvider);
        final list = await todos.createList(
          name: 'Umzug',
          kind: ListKinds.kanban,
          columns: const [todo, doing, done],
        );
        final card = await todos.createTodo(
          listId: list,
          title: 'Kisten packen',
          columnId: todo.id,
        );
        await container
            .read(pinboardRepositoryProvider)
            .addNode(
              pageId: page,
              kind: PinboardKinds.link,
              x: 0,
              y: 0,
              width: element.width.round(),
              height: element.height.round(),
              look: {
                WireFields.target: 'hiwiski://todo_list/$list',
                WireFields.linkView: PinboardLinkViews.content,
              },
            );
        // Far around it, as on a pinboard full of things: the whole map in view
        // shows the board small.
        for (final (x, y) in [(-900, -840), (1000, 900)]) {
          await container
              .read(pinboardRepositoryProvider)
              .addNode(
                pageId: page,
                kind: PinboardKinds.plain,
                x: x,
                y: y,
                width: 160,
                height: 40,
                text: 'Weit',
              );
        }
        return (page: page, card: card);
      }))!;
      await tester.runAsync(() async {
        final boards = container.read(boardRepositoryProvider);
        await boards.setPinboard(await boards.ensureStart(), ids.page);
      });
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // On the start page itself, as on a phone: the page's own scrolling around it.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _app(const StartScreen()),
        ),
      );
      await settle(tester);

      Future<String?> columnOf() async => (await tester.runAsync(
        () => (db.select(
          db.todos,
        )..where((row) => row.id.equals(ids.card))).getSingle(),
      ))!.columnId;

      Future<void> drag(KanbanColumn to) async {
        final card = find.byKey(TodoKeys.kanbanCard(ids.card));
        final gesture = await tester.startGesture(tester.getCenter(card));
        // A finger is never quite still while it holds.
        for (int i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          await gesture.moveBy(Offset(i.isEven ? 2 : -2, 1));
        }
        await tester.pump(kLongPressTimeout);
        // Then on, step by step, as a finger goes.
        final from = tester.getCenter(card);
        final goal = tester.getCenter(find.byKey(TodoKeys.kanbanColumn(to.id)));
        for (int step = 1; step <= 15; step++) {
          await gesture.moveTo(Offset.lerp(from, goal, step / 15)!);
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pump();
        await gesture.up();
        await settle(tester);
      }

      await drag(doing);
      expect(await columnOf(), equals(doing.id));
      await drag(done);
      expect(await columnOf(), equals(done.id));
      await drag(todo);
      expect(await columnOf(), equals(todo.id));
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('it opens with the whole map in view, and Fit brings it back', (
    tester,
  ) async {
    final seeded = await seed(tester);
    await show(tester, BoardPinboard(pageId: seeded.page));
    final screen = Offset.zero & const Size(1000, 800);
    // Far out of view, an element is not even built.
    bool inView(String text) {
      final shown = find.text(text);
      return shown.evaluate().isNotEmpty &&
          screen.contains(tester.getCenter(shown.first));
    }

    expect(inView('Fern'), isTrue);
    expect(inView('Milch'), isTrue);

    // Moved far off by hand: the map stays where it was put …
    await tester.dragFrom(const Offset(900, 700), const Offset(-1500, -1200));
    await settle(tester);
    expect(inView('Milch'), isFalse);

    // … until the button brings all of it back.
    await tester.tap(find.byKey(PinboardKeys.boardFit));
    await settle(tester);
    expect(inView('Fern'), isTrue);
    expect(inView('Milch'), isTrue);
  });

  group('a part chosen for the board', () {
    // Around the note, wider than high, on a screen of another shape — and not so
    // small that the closest zoom would keep it from filling the screen.
    const note = Rect.fromLTWH(400, 0, 600, 300);

    /// Whether [camera] shows all of [area], as large as the screen allows: its
    /// middle in the middle, and it fills the view one way.
    void framed(PinboardCamera camera, Rect area) {
      final view = camera.visible;
      expect(view.center.dx, closeTo(area.center.dx, 0.5));
      expect(view.center.dy, closeTo(area.center.dy, 0.5));
      expect(view.inflate(0.5).contains(area.topLeft), isTrue);
      expect(view.inflate(0.5).contains(area.bottomRight), isTrue);
      expect(
        (view.width - area.width).abs() < 0.5 ||
            (view.height - area.height).abs() < 0.5,
        isTrue,
      );
    }

    testWidgets('is what it opens on, and the button goes back to it', (
      tester,
    ) async {
      final seeded = await seed(tester);
      final camera = PinboardCamera();
      addTearDown(camera.dispose);
      await show(
        tester,
        PinboardOnBoard(pageId: seeded.page, area: note, camera: camera),
      );
      framed(camera, note);
      expect(find.byTooltip(_en.pinboardBoardArea), findsOneWidget);

      // Moved freely from there …
      await tester.dragFrom(const Offset(500, 400), const Offset(-600, -500));
      await settle(tester);
      expect(camera.visible.center.dx, greaterThan(note.right));

      // … until the button brings the part back, not the whole map.
      await tester.tap(find.byKey(PinboardKeys.boardFit));
      await settle(tester);
      framed(camera, note);
    });

    testWidgets('is placed below what lies over the board', (tester) async {
      final seeded = await seed(tester);
      final camera = PinboardCamera();
      addTearDown(camera.dispose);
      await show(
        tester,
        MediaQuery(
          data: const MediaQueryData(
            size: Size(1000, 800),
            padding: .only(top: 200),
          ),
          child: PinboardOnBoard(
            pageId: seeded.page,
            area: note,
            camera: camera,
          ),
        ),
      );
      // In the free part below the 200 covered at the top, not in the whole view.
      final view = camera.shown;
      expect(view.center.dx, closeTo(note.center.dx, 0.5));
      expect(view.center.dy, closeTo(note.center.dy, 0.5));
      expect(view.inflate(0.5).contains(note.topLeft), isTrue);
      expect(camera.visible.top, lessThan(note.top - 50));
    });

    testWidgets('elsewhere moves the board there', (tester) async {
      final seeded = await seed(tester);
      final camera = PinboardCamera();
      addTearDown(camera.dispose);
      await show(
        tester,
        PinboardOnBoard(pageId: seeded.page, area: note, camera: camera),
      );
      const far = Rect.fromLTWH(1700, 1300, 400, 300);
      await show(
        tester,
        PinboardOnBoard(pageId: seeded.page, area: far, camera: camera),
      );
      framed(camera, far);
    });

    testWidgets('is chosen as seen, and the whole pinboard comes back', (
      tester,
    ) async {
      final seeded = await seed(tester);
      await tester.runAsync(() async {
        final boards = container.read(boardRepositoryProvider);
        final board = await boards.ensureStart();
        await boards.setPinboard(board, seeded.page);
      });
      Future<Rect?> stored() async {
        final row = await tester.runAsync(
          () =>
              (db.select(db.boards)
                    ..where((row) => row.kind.equals(BoardKinds.deviceStart)))
                  .getSingle(),
        );
        final area = row!.pinboardArea;
        if (area == null) return null;
        final json = jsonDecode(area) as Map<String, dynamic>;
        return Rect.fromLTWH(
          (json[WireFields.x] as int).toDouble(),
          (json[WireFields.y] as int).toDouble(),
          (json[WireFields.width] as int).toDouble(),
          (json[WireFields.height] as int).toDouble(),
        );
      }

      await show(tester, const StartSetupScreen());
      expect(find.text(_en.boardPinboardAreaWhole), findsOneWidget);
      expect(find.byKey(BoardKeys.pinboardAreaReset), findsNothing);

      await tester.tap(find.byKey(BoardKeys.pinboardArea));
      await settle(tester);
      expect(find.byType(PinboardAreaScreen), findsOneWidget);
      // A tap opens nothing while the part is chosen.
      await tester.tap(inLink(find.text('Milch')), warnIfMissed: false);
      await settle(tester);
      expect(find.byType(PinboardAreaScreen), findsOneWidget);

      // Under the start page's greeting, as the start page shows it.
      expect(find.textContaining('Anna'), findsOneWidget);
      expect(find.text(_en.boardPinboardAreaHintStart), findsOneWidget);

      await tester.dragFrom(const Offset(500, 500), const Offset(-200, -150));
      await settle(tester);
      // What is seen below the greeting, not what runs under it.
      final seen = tester
          .widget<PinboardOnBoard>(find.byType(PinboardOnBoard))
          .camera!
          .shown;
      final milk = tester.getRect(inLink(find.text('Milch')));
      await tester.tap(find.byKey(PinboardKeys.areaTake));
      await settle(tester);

      expect(find.byType(PinboardAreaScreen), findsNothing);
      final area = (await stored())!;
      expect(area.left, equals(seen.left.roundToDouble()));
      expect(area.top, equals(seen.top.roundToDouble()));
      expect(area.right, equals(seen.right.roundToDouble()));
      expect(area.bottom, equals(seen.bottom.roundToDouble()));
      expect(find.text(_en.boardPinboardAreaOwn), findsOneWidget);

      // The start page opens on it — with the pinboard where it lay while it was
      // chosen.
      await show(tester, const StartScreen());
      expect(
        tester.widget<PinboardOnBoard>(find.byType(PinboardOnBoard)).area,
        equals(area),
      );
      final shown = tester.getRect(inLink(find.text('Milch')));
      expect(shown.left, closeTo(milk.left, 1));
      expect(shown.top, closeTo(milk.top, 1));
      expect(shown.width, closeTo(milk.width, 1));

      // Back to the whole pinboard.
      await show(tester, const StartSetupScreen());
      await tester.tap(find.byKey(BoardKeys.pinboardAreaReset));
      await settle(tester);
      expect(await stored(), isNull);
      expect(find.text(_en.boardPinboardAreaWhole), findsOneWidget);
    });

    testWidgets('goes when another pinboard is chosen', (tester) async {
      final seeded = await seed(tester);
      final area = await tester.runAsync(() async {
        final other = await container
            .read(wikiRepositoryProvider)
            .createPage(title: 'Flur', kind: PageKinds.pinboard);
        final boards = container.read(boardRepositoryProvider);
        Future<Board> board() async =>
            (await boards.watchBoards().first).single;
        await boards.setPinboard(
          await boards.ensure(BoardKinds.dashboard),
          seeded.page,
        );
        await boards.setPinboardArea(await board(), note);
        final chosen = (await board()).pinboardArea;
        await boards.setPinboard(await board(), other);
        return (chosen: chosen, after: (await board()).pinboardArea);
      });
      expect(area!.chosen, equals(note));
      expect(area.after, isNull);
    });
  });

  testWidgets('a pinboard that is gone says so instead', (tester) async {
    await show(tester, const BoardPinboard(pageId: 'gone'));

    expect(find.text(_en.pinboardBoardGone), findsOneWidget);
    expect(find.byKey(PinboardKeys.canvas), findsNothing);
  });

  testWidgets(
    'the current week moves on at midnight while the board shows it',
    (tester) async {
      // Sunday of week 28, a minute before midnight.
      final start = DateTime(2027, 7, 18, 23, 59);
      final since = tester.binding.clock.now();
      await withClock(
        Clock(() => start.add(tester.binding.clock.now().difference(since))),
        () async {
          final page = (await tester.runAsync(() async {
            final page = await container
                .read(wikiRepositoryProvider)
                .createPage(title: 'Woche', kind: PageKinds.pinboard);
            final calendar = await container
                .read(calendarRepositoryProvider)
                .createCalendar(name: 'Familie', colorToken: ColorTokens.blue);
            await container
                .read(pinboardRepositoryProvider)
                .addNode(
                  pageId: page,
                  kind: PinboardKinds.calendar,
                  x: 0,
                  y: 0,
                  width: 700,
                  height: 360,
                  look: {WireFields.calendars: calendar},
                );
            return page;
          }))!;
          await show(tester, BoardPinboard(pageId: page));
          expect(find.textContaining('Week 28'), findsOneWidget);

          await tester.pump(const Duration(minutes: 2));
          await settle(tester);
          expect(find.textContaining('Week 29'), findsOneWidget);
        },
      );
    },
  );

  testWidgets('the start page shows the chosen pinboard and nothing to set it '
      'up; that is under Customise', (tester) async {
    final seeded = await seed(tester);
    await tester.runAsync(() async {
      final boards = container.read(boardRepositoryProvider);
      final board = await boards.ensureStart();
      await boards.setPinboard(board, seeded.page);
    });
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _app(const StartScreen()),
      ),
    );
    await settle(tester);

    expect(find.byKey(PinboardKeys.boardFit), findsOneWidget);
    expect(inLink(find.text('Milch')), findsOneWidget);
    // The pinboard runs under the greeting, which lies over it.
    final canvas = tester.getRect(find.byKey(PinboardKeys.canvas));
    final greeting = tester.getRect(find.textContaining('Anna'));
    expect(canvas.top, lessThanOrEqualTo(greeting.top));
    // Only the header and what it shows.
    expect(find.byKey(BoardKeys.pinboardField), findsNothing);
    expect(find.byIcon(HiwiskiSymbols.tune), findsNothing);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _app(const StartSetupScreen()),
      ),
    );
    await settle(tester);
    expect(find.byKey(BoardKeys.pinboardField), findsOneWidget);
    // A pinboard is shown instead: no widgets to add meanwhile.
    expect(find.text(_en.startSetupWidgets), findsNothing);

    await tester.tap(find.byKey(BoardKeys.pinboardField));
    await settle(tester);
    await tester.tap(find.text(_en.boardPinboardNone).last);
    await settle(tester);
    expect(find.text(_en.startSetupWidgets), findsOneWidget);
    final board = await tester.runAsync(
      () => (db.select(
        db.boards,
      )..where((row) => row.kind.equals(BoardKinds.deviceStart))).getSingle(),
    );
    expect(board!.pinboardId, isNull);
  });

  group('on the wall tablet', () {
    late HiwiskiDatabase tiles;
    late _PinboardKiosk kiosk;
    late ProviderContainer tablet;

    setUp(() async {
      tiles = HiwiskiDatabase(NativeDatabase.memory());
      kiosk = _PinboardKiosk(tiles);
      tablet = ProviderContainer(
        retry: noRetry,
        overrides: [
          databaseProvider.overrideWithValue(db),
          kioskDatabaseProvider.overrideWithValue(tiles),
          localSettingsProvider.overrideWithValue(await LocalSettings.open()),
          deviceTimeZoneProvider.overrideWithValue('Europe/Berlin'),
          kioskRepositoryProvider.overrideWithValue(kiosk),
        ],
      );
    });

    tearDown(() async {
      tablet.dispose();
      await tiles.close();
    });

    Future<void> open(WidgetTester tester) async {
      // The wakelock plugin has no implementation in tests.
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
        (_) async =>
            const StandardMessageCodec().encodeMessage(<Object?>[null]),
      );
      tester.view.physicalSize = const Size(1000, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: tablet,
          child: _app(const KioskScreen(token: 't')),
        ),
      );
      await settle(tester);
    }

    testWidgets('it opens on the part chosen for it', (tester) async {
      kiosk.area = const PinboardArea(x: -40, y: 20, width: 800, height: 450);
      await open(tester);
      expect(
        tester.widget<PinboardOnBoard>(find.byType(PinboardOnBoard)).area,
        equals(const Rect.fromLTWH(-40, 20, 800, 450)),
      );
    });

    testWidgets('nothing opens on it and no text changes', (tester) async {
      kiosk.extras = true;
      await open(tester);

      // A note's box is the note's text: ticking it would edit the note.
      await tester.tap(
        inNote(find.byIcon(HiwiskiSymbols.checkBoxOutlineBlank)),
        warnIfMissed: false,
      );
      await settle(tester);
      expect(kiosk.pushes, equals(0));

      // A tap on a task, the list's title or an event opens nothing — the tablet
      // has no router to leave for, so any attempt would throw.
      await tester.tap(inLink(find.text('Milch')), warnIfMissed: false);
      await settle(tester);
      await tester.tap(inLink(find.text('Einkauf')).first, warnIfMissed: false);
      await settle(tester);
      final event = find.textContaining('Zahnarzt');
      expect(event, findsWidgets);
      await tester.tap(event.first, warnIfMissed: false);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets('a tick goes out under the board\'s address', (tester) async {
      await open(tester);
      expect(find.byKey(PinboardKeys.boardFit), findsOneWidget);
      expect(inLink(find.text('Milch')), findsOneWidget);

      await tester.tap(
        inLink(find.byIcon(HiwiskiSymbols.checkBoxOutlineBlank)),
      );
      await settle(tester);
      expect(kiosk.pushes, equals(1));
      expect(kiosk.sent.single, containsPair(WireFields.status, 'DONE'));
    });

    testWidgets('a card moves on the tablet again and again, by mouse', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      kiosk.kanban = true;
      await open(tester);

      Future<void> drag(String column) async {
        final gesture = await tester.startGesture(
          tester.getCenter(
            find.byKey(TodoKeys.kanbanCard(_PinboardKiosk.taskId)),
          ),
          kind: .mouse,
        );
        await tester.pump();
        await gesture.moveBy(const Offset(20, 0));
        await tester.pump();
        await gesture.moveTo(
          tester.getCenter(find.byKey(TodoKeys.kanbanColumn(column))),
        );
        await tester.pump();
        await gesture.up();
        await settle(tester);
      }

      await drag('c-doing');
      expect(kiosk.task['columnId'], equals('c-doing'));
      await drag('c-done');
      expect(kiosk.task['columnId'], equals('c-done'));
      await drag('c-todo');
      expect(kiosk.task['columnId'], equals('c-todo'));
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('a card moves on the tablet again and again', (tester) async {
      kiosk.kanban = true;
      await open(tester);
      expect(
        find.byKey(TodoKeys.kanbanCard(_PinboardKiosk.taskId)),
        findsOneWidget,
      );

      Future<void> drag(String column) async {
        final gesture = await tester.startGesture(
          tester.getCenter(
            find.byKey(TodoKeys.kanbanCard(_PinboardKiosk.taskId)),
          ),
        );
        await tester.pump(
          kLongPressTimeout + const Duration(milliseconds: 100),
        );
        await gesture.moveBy(const Offset(20, 0));
        await tester.pump();
        await gesture.moveTo(
          tester.getCenter(find.byKey(TodoKeys.kanbanColumn(column))),
        );
        await tester.pump();
        await gesture.up();
        await settle(tester);
      }

      await drag('c-doing');
      expect(kiosk.task['columnId'], equals('c-doing'));
      await drag('c-done');
      expect(kiosk.task['columnId'], equals('c-done'));
      await drag('c-todo');
      expect(kiosk.task['columnId'], equals('c-todo'));
      expect(kiosk.pushes, equals(3));
    });

    testWidgets(
      'without the server it is only looked at, and says since when',
      (tester) async {
        await open(tester);
        kiosk.offline = true;
        // The next load — after a change somewhere, or the retry — finds no server.
        kiosk.events.add(1);
        await settle(tester);

        expect(find.textContaining('No connection'), findsOneWidget);
        expect(kiosk.readOnly, isTrue);
        // The task stays where it was: its box is not ticked, nothing goes out.
        await tester.tap(
          inLink(find.byIcon(HiwiskiSymbols.checkBoxOutlineBlank)),
          warnIfMissed: false,
        );
        await settle(tester);
        expect(kiosk.pushes, equals(0));
      },
    );
  });
}

final _en = lookupL(const Locale('en'));

Widget _app(Widget home) => MaterialApp(
  theme: HiwiskiTheme.light(),
  localizationsDelegates: const [
    L.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: L.supportedLocales,
  locale: const Locale('en'),
  home: home,
);

Future<void> settle(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(seconds: 1));
}

class _NoSync implements SyncTrigger {
  @override
  Future<void> syncNow() async {}
}

/// The wall tablet's server: a board that shows a pinboard with a task list on it,
/// which the board may tick off.
class _PinboardKiosk implements KioskRepository {
  _PinboardKiosk(this._tiles);

  final HiwiskiDatabase _tiles;

  static const _page = '01900000-0000-7000-8000-000000000001';
  static const _node = '01900000-0000-7000-8000-000000000002';
  static const _list = '01900000-0000-7000-8000-000000000003';
  static const _task = '01900000-0000-7000-8000-000000000004';

  bool offline = false;
  bool readOnly = false;
  int pushes = 0;
  final sent = <Map<String, dynamic>>[];
  final events = StreamController<int>.broadcast();
  final _written = StreamController<void>.broadcast();
  final _levels = StreamController<void>.broadcast();

  @override
  Future<BoardView> publicBoard(String token) async {
    if (offline) throw const HiwiskiFailure.network();
    return BoardView(
      boardId: 'b1',
      ownerId: 'flur',
      layout: .grid,
      columns: 4,
      widgets: const [],
      pinboardId: _page,
      pinboardArea: area,
    );
  }

  /// The part of the pinboard chosen for the board.
  PinboardArea? area;

  /// The list as a Kanban board with three columns, its task in the first.
  bool kanban = false;

  /// A note with a box and a week of a calendar with an event besides.
  bool extras = false;

  static const _note = '01900000-0000-7000-8000-000000000005';
  static const _week = '01900000-0000-7000-8000-000000000006';
  static const _calendar = '01900000-0000-7000-8000-000000000007';
  static const _event = '01900000-0000-7000-8000-000000000008';

  static const columns = [
    {'id': 'c-todo', 'name': 'To do', 'colorToken': 'BLUE', 'done': false},
    {'id': 'c-doing', 'name': 'Doing', 'colorToken': 'TEAL', 'done': false},
    {'id': 'c-done', 'name': 'Done', 'colorToken': 'GREEN', 'done': true},
  ];

  /// The task as the server holds it — what a push changed is in it.
  final task = <String, dynamic>{
    'listId': _list,
    'title': 'Milch',
    'status': 'OPEN',
  };
  int taskVersion = 2;

  static const taskId = _task;

  @override
  Future<void> refreshTiles(String token) => replaceTiles(_tiles, [
    ChangeEnvelope(
      seq: 1,
      entityType: EntityTypes.todoList,
      entityId: _list,
      op: .upsert,
      version: 1,
      ownerId: 'anna',
      fields: kanban
          ? {'name': 'Umzug', 'kind': 'KANBAN', 'columns': columns}
          : {'name': 'Einkauf', 'kind': 'STANDARD'},
    ),
    ChangeEnvelope(
      seq: 2,
      entityType: EntityTypes.todo,
      entityId: _task,
      op: .upsert,
      version: taskVersion,
      ownerId: 'anna',
      containerType: EntityTypes.todoList,
      containerId: _list,
      fields: {
        ...task,
        if (kanban && task['columnId'] == null) 'columnId': 'c-todo',
      },
    ),
    const ChangeEnvelope(
      seq: 3,
      entityType: EntityTypes.wikiPage,
      entityId: _page,
      op: .upsert,
      version: 3,
      ownerId: 'anna',
      fields: {'title': 'Küche', 'kind': 'PINBOARD'},
    ),
    const ChangeEnvelope(
      seq: 4,
      entityType: EntityTypes.pinboardNode,
      entityId: _node,
      op: .upsert,
      version: 4,
      ownerId: 'anna',
      containerType: EntityTypes.wikiPage,
      containerId: _page,
      fields: {
        'kind': 'LINK',
        'x': 0,
        'y': 0,
        'width': 900,
        'height': 600,
        'target': 'hiwiski://todo_list/$_list',
        'linkView': 'CONTENT',
      },
    ),
    if (extras) ...[
      const ChangeEnvelope(
        seq: 5,
        entityType: EntityTypes.pinboardNode,
        entityId: _note,
        op: .upsert,
        version: 5,
        ownerId: 'anna',
        containerType: EntityTypes.wikiPage,
        containerId: _page,
        fields: {
          'kind': 'NOTE',
          'x': 1000,
          'y': 0,
          'width': 240,
          'height': 160,
          'text': '- [ ] Blumen gießen',
        },
      ),
      const ChangeEnvelope(
        seq: 6,
        entityType: EntityTypes.calendar,
        entityId: _calendar,
        op: .upsert,
        version: 6,
        ownerId: 'anna',
        fields: {'name': 'Familie', 'colorToken': 'BLUE', 'kind': 'LOCAL'},
      ),
      ChangeEnvelope(
        seq: 7,
        entityType: EntityTypes.event,
        entityId: _event,
        op: .upsert,
        version: 7,
        ownerId: 'anna',
        containerType: EntityTypes.calendar,
        containerId: _calendar,
        fields: {
          'calendarId': _calendar,
          'title': 'Zahnarzt',
          'timeForm': 'TIMED',
          'startsAt': clock.now().toUtc().toIso8601String(),
          'endsAt': clock
              .now()
              .add(const Duration(hours: 1))
              .toUtc()
              .toIso8601String(),
        },
      ),
      const ChangeEnvelope(
        seq: 8,
        entityType: EntityTypes.pinboardNode,
        entityId: _week,
        op: .upsert,
        version: 8,
        ownerId: 'anna',
        containerType: EntityTypes.wikiPage,
        containerId: _page,
        fields: {
          'kind': 'CALENDAR',
          'x': 0,
          'y': 700,
          'width': 900,
          'height': 400,
          'calendars': _calendar,
        },
      ),
    ],
  ]);

  @override
  Stream<int> changes(String token) => events.stream;

  @override
  Stream<void> get written => _written.stream;

  @override
  late final SyncTrigger trigger = _Sends(_written);

  @override
  Future<bool> push(String token) async {
    final entries = await Outbox(_tiles).pending();
    if (entries.isEmpty) return false;
    pushes++;
    for (final entry in entries) {
      final fields = jsonDecode(entry.fields) as Map<String, dynamic>;
      sent.add(fields);
      // What the server takes: the task changes, and its version with it.
      task.addAll(fields);
      taskVersion += 10;
      await Outbox(_tiles).remove(entry.mutationId);
    }
    return true;
  }

  @override
  void setReadOnly({required bool readOnly}) {
    this.readOnly = readOnly;
    _levels.add(null);
  }

  @override
  Stream<AccessLevel?> watchLevel(ItemRef target) async* {
    AccessLevel now() =>
        readOnly || target.type != EntityTypes.todoList ? .read : .check;
    yield now();
    await for (final _ in _levels.stream) {
      yield now();
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Sends implements SyncTrigger {
  _Sends(this._signal);

  final StreamController<void> _signal;

  @override
  Future<void> syncNow() async => _signal.add(null);
}
