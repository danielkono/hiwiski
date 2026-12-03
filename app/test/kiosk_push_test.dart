import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/data/board/kiosk_repository.dart';
import 'package:hiwiski/features/board/kiosk/view/kiosk_screen.dart';
import 'package:hiwiski/features/todo/view/todo_keys.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// The wall tablet sends what it ticks off under the board's address — through the
/// real repository, against a server that, like the real one, keeps each field's
/// version and lets a change built on an older one lose.
///
/// A card moved on the tablet moved once: the tablet has no device the server could
/// tell its own earlier change by, and a second move carried the version from before
/// the first. It lost against the tablet's own move, silently, and the card jumped
/// back.
void main() {
  late HiwiskiDatabase device;
  late HiwiskiDatabase tiles;
  late _BoardServer server;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    device = HiwiskiDatabase(NativeDatabase.memory());
    tiles = HiwiskiDatabase(NativeDatabase.memory());
    server = _BoardServer();
    final api = HiwiskiApi(tokens: NoTokens(), baseUrl: 'http://hiwiski.test');
    api.dio.httpClientAdapter = server;
    container = ProviderContainer(
      retry: noRetry,
      overrides: [
        databaseProvider.overrideWithValue(device),
        kioskDatabaseProvider.overrideWithValue(tiles),
        localSettingsProvider.overrideWithValue(await LocalSettings.open()),
        deviceTimeZoneProvider.overrideWithValue('Europe/Berlin'),
        hiwiskiApiProvider.overrideWithValue(api),
        kioskRepositoryProvider.overrideWith((_) => _WithoutStream(api, tiles)),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await tiles.close();
    await device.close();
  });

  Future<void> settle(WidgetTester tester) async {
    for (int i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> drag(WidgetTester tester, String column) async {
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(TodoKeys.kanbanCard(_BoardServer.card))),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();
    await gesture.moveTo(
      tester.getCenter(find.byKey(TodoKeys.kanbanColumn(column))),
    );
    await tester.pump();
    await gesture.up();
    await settle(tester);
  }

  Future<void> open(WidgetTester tester) async {
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
      (_) async => const StandardMessageCodec().encodeMessage(<Object?>[null]),
    );
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: HiwiskiTheme.light(),
          localizationsDelegates: const [
            L.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: L.supportedLocales,
          locale: const Locale('en'),
          home: const KioskScreen(token: 't'),
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('a card moves again while the board is still loading after the '
      'last move', (tester) async {
    await open(tester);
    expect(find.byKey(TodoKeys.kanbanCard(_BoardServer.card)), findsOneWidget);

    // The load after the first move is slow to come back: the tablet still holds the
    // version from before it.
    server.holdContent();
    await drag(tester, 'c-doing');
    expect(server.column, equals('c-doing'));
    await drag(tester, 'c-done');
    expect(server.column, equals('c-done'));

    server.releaseContent();
    await settle(tester);
    await drag(tester, 'c-todo');
    expect(server.column, equals('c-todo'));
    expect(server.conflicts, equals(0));
    // Gone from the screen, the board stops waiting to try again.
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgets('a load asked for before the last move does not take it back', (
    tester,
  ) async {
    await open(tester);

    server.holdContent();
    await drag(tester, 'c-doing');
    // Moved again while the load after the first move is still on its way.
    await drag(tester, 'c-done');
    expect(server.column, equals('c-done'));

    // That load comes back with the board as it was after the first move.
    server.releaseOne();
    await settle(tester);
    final shown = await tester.runAsync(() => tiles.select(tiles.todos).get());
    expect(shown!.single.columnId, equals('c-done'));

    server.releaseContent();
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });
}

/// The real repository, without the event stream: its ticket and connection are no
/// part of this.
class _WithoutStream extends KioskRepository {
  _WithoutStream(super.api, super.tiles);

  @override
  Stream<int> changes(String token) => const .empty();
}

/// A board server: the board, its content, and pushes that keep each field's version.
class _BoardServer implements HttpClientAdapter {
  static const card = '01900000-0000-7000-8000-0000000000c1';
  static const _list = '01900000-0000-7000-8000-0000000000a1';
  static const _page = '01900000-0000-7000-8000-0000000000e1';
  static const _node = '01900000-0000-7000-8000-0000000000f1';

  int _seq = 10;
  int _version = 10;
  final _fieldSeq = <String, int>{};
  final _fields = <String, dynamic>{
    'listId': _list,
    'title': 'Kisten packen',
    'status': 'OPEN',
    'columnId': 'c-todo',
  };
  int conflicts = 0;

  /// Held, each content is answered only when let go — with the state it was asked
  /// for in, as a slow answer would be.
  bool _holding = false;
  final _waiting = <Completer<void>>[];

  String? get column => _fields['columnId'] as String?;

  void holdContent() => _holding = true;

  /// Lets the oldest content held go.
  void releaseOne() {
    if (_waiting.isNotEmpty) _waiting.removeAt(0).complete();
  }

  void releaseContent() {
    _holding = false;
    for (final waiting in _waiting) {
      waiting.complete();
    }
    _waiting.clear();
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    if (path.endsWith('/content')) {
      final content = _content();
      if (_holding) {
        final waiting = Completer<void>();
        _waiting.add(waiting);
        await waiting.future;
      }
      return _json(content);
    }
    if (path.endsWith('/push')) {
      // The request as it would go over the wire: its models encoded.
      final body = jsonDecode(jsonEncode(options.data)) as Map<String, dynamic>;
      return _json(_push(body));
    }
    return _json({
      'boardId': 'b1',
      'ownerId': 'anna',
      'layout': 'GRID',
      'columns': 4,
      'widgets': <Object>[],
      'pinboardId': _page,
    });
  }

  /// As the server: a field changed since the version the change built on loses.
  Map<String, dynamic> _push(Map<String, dynamic> body) {
    final results = <Map<String, dynamic>>[];
    for (final mutation in (body['mutations'] as List).cast<Map>()) {
      final base = (mutation['baseVersion'] as num?)?.toInt() ?? 0;
      final fields = (mutation['fields'] as Map).cast<String, dynamic>();
      final lost = [
        for (final name in fields.keys)
          if ((_fieldSeq[name] ?? 0) > base) name,
      ];
      if (lost.isNotEmpty) {
        conflicts++;
        results.add({
          'mutationId': mutation['mutationId'],
          'status': 'conflict',
          'entityId': mutation['entityId'],
          'version': _version,
          'conflictFields': lost,
        });
        continue;
      }
      _seq++;
      _version = _seq;
      for (final entry in fields.entries) {
        _fields[entry.key] = entry.value;
        _fieldSeq[entry.key] = _seq;
      }
      results.add({
        'mutationId': mutation['mutationId'],
        'status': 'applied',
        'entityId': mutation['entityId'],
        'version': _version,
      });
    }
    return {'results': results, 'latestSeq': _seq};
  }

  Map<String, dynamic> _content() => {
    'items': [
      {
        'seq': 1,
        'entityType': 'TODO_LIST',
        'entityId': _list,
        'op': 'upsert',
        'version': 1,
        'ownerId': 'anna',
        'fields': {
          'name': 'Umzug',
          'kind': 'KANBAN',
          'columns': [
            {
              'id': 'c-todo',
              'name': 'To do',
              'colorToken': 'BLUE',
              'done': false,
            },
            {
              'id': 'c-doing',
              'name': 'Doing',
              'colorToken': 'TEAL',
              'done': false,
            },
            {
              'id': 'c-done',
              'name': 'Done',
              'colorToken': 'GREEN',
              'done': true,
            },
          ],
        },
      },
      {
        'seq': 2,
        'entityType': 'TODO',
        'entityId': card,
        'op': 'upsert',
        'version': _version,
        'ownerId': 'anna',
        'containerType': 'TODO_LIST',
        'containerId': _list,
        'fields': Map<String, dynamic>.from(_fields),
      },
      {
        'seq': 3,
        'entityType': 'WIKI_PAGE',
        'entityId': _page,
        'op': 'upsert',
        'version': 3,
        'ownerId': 'anna',
        'fields': {'title': 'Küche', 'kind': 'PINBOARD'},
      },
      {
        'seq': 4,
        'entityType': 'PINBOARD_NODE',
        'entityId': _node,
        'op': 'upsert',
        'version': 4,
        'ownerId': 'anna',
        'containerType': 'WIKI_PAGE',
        'containerId': _page,
        'fields': {
          'kind': 'LINK',
          'x': 0,
          'y': 0,
          'width': 900,
          'height': 600,
          'target': 'hiwiski://todo_list/$_list',
          'linkView': 'CONTENT',
        },
      },
    ],
    'access': [
      {'itemType': 'TODO_LIST', 'itemId': _list, 'level': 'CHECK'},
    ],
    'members': <Object>[],
  };

  static ResponseBody _json(Object body) => .fromString(
    jsonEncode(body),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}
