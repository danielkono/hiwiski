import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/common/app_log.dart';
import 'package:hiwiski/core/storage/app_log_recorder.dart';
import 'package:hiwiski/core/storage/log_files.dart';

/// **The app log records only what was switched on, and keeps it only as long as
/// chosen** — never more than its cap, whatever is written.
void main() {
  const on = AppLogSettings(enabled: true);
  final start = DateTime.utc(2026, 12, 26, 9);

  late MemoryLogFiles files;

  setUp(() => files = MemoryLogFiles());
  tearDown(() => AppLog.attach(null));

  AppLogRecorder recorder({
    AppLogSettings settings = on,
    LogEngine engine = .app,
  }) {
    final recorder = AppLogRecorder(
      files: files,
      engine: engine,
      settings: settings,
      header: const {'version': '2026.1.16'},
    );
    AppLog.attach(recorder);
    return recorder;
  }

  test('off, nothing is written — not even the header', () async {
    final log = recorder(settings: const AppLogSettings());
    await log.open();
    AppLog.action('page.opened', {'route': '/tasks'});
    AppLog.error('provider failed', StateError('x'));

    expect(await log.read(), isEmpty);
    expect(await files.list(), isEmpty);
  });

  test('switched on, the log begins with what the app is', () async {
    final log = recorder(settings: const AppLogSettings());
    await log.open();
    await log.apply(on);
    AppLog.action('page.opened', {'route': '/tasks'});

    final entries = await log.read();
    expect(entries.map((e) => e.event), equals(['app.start', 'page.opened']));
    expect(entries.first.fields, equals({'version': '2026.1.16'}));
    expect(entries.last.fields, equals({'route': '/tasks'}));
  });

  test('only the kinds switched on are recorded', () async {
    final log = recorder(
      settings: const AppLogSettings(enabled: true, kinds: {.sync}),
    );
    AppLog.action('page.opened');
    AppLog.network('http.request');
    AppLog.sync('sync.done');

    final entries = await log.read();
    expect(entries.map((e) => e.event), equals(['sync.done']));
  });

  test(
    'an error is written at once, the rest when the buffer is due',
    () async {
      final log = recorder();
      AppLog.action('page.opened');
      await pumpEventQueue();
      expect(await _lines(files), isEmpty);

      // The app may not live to write it later.
      AppLog.error('provider failed', StateError('broken'));
      await pumpEventQueue();
      expect(await _lines(files), hasLength(2));

      AppLog.sync('sync.done');
      await log.flush();
      expect(await _lines(files), hasLength(3));
    },
  );

  test('what is older than the reach is gone, file and entry', () async {
    final log = recorder(
      settings: const AppLogSettings(
        enabled: true,
        retention: Duration(minutes: 15),
      ),
    );
    await withClock(Clock.fixed(start), () async {
      AppLog.sync('sync.done');
      await log.flush();
    });
    await withClock(
      Clock.fixed(start.add(const Duration(minutes: 10))),
      () async {
        AppLog.sync('sync.offline');
        await log.flush();
      },
    );

    final later = start.add(const Duration(minutes: 20));
    final entries = await withClock(Clock.fixed(later), log.read);
    expect(entries.map((e) => e.event), equals(['sync.offline']));
    expect(await files.list(), hasLength(1));
  });

  test('beyond its cap the oldest segments go first', () async {
    final big = '${'x' * (2 * 1024 * 1024)}\n';
    for (int minute = 0; minute < 6; minute++) {
      await withClock(
        Clock.fixed(start.add(Duration(minutes: minute))),
        () => files.append('background-$minute', big),
      );
    }
    final log = recorder(
      settings: const AppLogSettings(
        enabled: true,
        retention: Duration(days: 1),
      ),
    );
    await withClock(
      Clock.fixed(start.add(const Duration(minutes: 7))),
      log.open,
    );

    final names = [for (final segment in await files.list()) segment.name];
    expect(names, isNot(contains('background-0')));
    final size = (await files.list()).fold<int>(0, (sum, s) => sum + s.size);
    expect(size, lessThanOrEqualTo(AppLogRecorder.sizeCap));
  });

  test('both engines are read as one log, in order of time', () async {
    final app = recorder();
    final background = AppLogRecorder(
      files: files,
      engine: .background,
      settings: on,
    );
    await withClock(Clock.fixed(start), () async {
      background.add(const LogEvent(kind: .app, event: 'background.started'));
      await background.flush();
    });
    await withClock(
      Clock.fixed(start.add(const Duration(seconds: 1))),
      () async {
        AppLog.sync('sync.done');
        await app.flush();
      },
    );
    await withClock(
      Clock.fixed(start.add(const Duration(seconds: 2))),
      () async {
        background.add(const LogEvent(kind: .app, event: 'background.done'));
        await background.flush();
      },
    );

    final entries = await withClock(Clock.fixed(start), app.read);
    expect(
      entries.map((e) => '${e.engine} ${e.event}'),
      equals([
        'background background.started',
        'app sync.done',
        'background background.done',
      ]),
    );
  });

  test('a line cut off in the middle is left out, the rest is read', () async {
    final log = recorder();
    AppLog.sync('sync.done');
    await log.flush();
    await files.append('app-0', '{"v":1,"time":"2026-12-26T0');

    expect((await log.read()).map((e) => e.event), equals(['sync.done']));
  });

  test('delete takes the whole log, the background part too', () async {
    final log = recorder();
    await files.append('background-1', '');
    AppLog.sync('sync.done');
    await log.flush();

    await log.clear();
    expect(await files.list(), isEmpty);
    expect(await log.read(), isEmpty);
  });

  test('switched off, it stops writing and keeps what it has', () async {
    final log = recorder();
    AppLog.sync('sync.done');
    await log.apply(const AppLogSettings());
    AppLog.sync('sync.offline');

    expect((await log.read()).map((e) => e.event), equals(['sync.done']));
  });
}

Future<List<String>> _lines(MemoryLogFiles files) async => [
  for (final segment in await files.list())
    ...(await files.read(segment.name)).split('\n').where((l) => l.isNotEmpty),
];
