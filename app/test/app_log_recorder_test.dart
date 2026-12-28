import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/common/app_log.dart';
import 'package:hiwiski/core/common/log_record.dart';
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

  // On the web a busy hour filled the cap, and the log reached back far less than
  // the days chosen without a word.
  test('what the cap took, the log says, with how far it took', () async {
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
    final entries = await withClock(
      Clock.fixed(start.add(const Duration(minutes: 7))),
      () async {
        await log.open();
        return log.read();
      },
    );

    final trimmed = entries.where(
      (entry) => entry.event == LogFormat.trimmedEvent,
    );
    expect(trimmed, hasLength(1));
    expect(
      DateTime.parse(
        trimmed.single.fields[LogFormat.trimmedUntilKey]! as String,
      ),
      equals(start.add(const Duration(minutes: 1))),
      reason: 'twelve MB and their line ends: the second segment goes too',
    );
  });

  test('a log within its cap says nothing of it', () async {
    final log = recorder();
    final entries = await withClock(Clock.fixed(start), () async {
      await log.open();
      AppLog.sync('sync.done');
      return log.read();
    });
    expect(
      entries.where((entry) => entry.event == LogFormat.trimmedEvent),
      isEmpty,
    );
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
    // Still recording, it begins anew with what the app is — at once, in a segment
    // of its own: an export made afterwards says which app and device wrote it.
    expect(
      (await files.list()).map((segment) => segment.name),
      everyElement(startsWith('app-')),
    );
    final entries = await log.read();
    expect(entries.map((e) => e.event), equals(['app.start']));
    expect(entries.single.fields, equals({'version': '2026.1.16'}));
  });

  test('switched off, delete leaves nothing at all', () async {
    final log = recorder(settings: const AppLogSettings());
    await files.append('app-1', '');

    await log.clear();
    expect(await log.read(), isEmpty);
    expect(await files.list(), isEmpty);
  });

  test('a delete that failed does not stop the log', () async {
    final failing = _FailingDelete();
    final log = AppLogRecorder(files: failing, engine: .app, settings: on);
    AppLog.attach(log);
    AppLog.sync('sync.done');
    await log.flush();

    failing.fails = true;
    await expectLater(log.clear(), throwsA(isA<FileSystemException>()));
    failing.fails = false;

    AppLog.sync('sync.offline');
    expect(
      (await log.read()).map((e) => e.event),
      containsAllInOrder(['sync.done', 'app.start', 'sync.offline']),
    );
    expect(await log.size(), greaterThan(0));
    // A change of the settings goes through too, instead of failing with the delete.
    await log.apply(const AppLogSettings(enabled: true, kinds: {.sync}));
    expect(log.settings.kinds, equals({LogKind.sync}));
  });

  test('after a delete an error on screen is recorded anew', () async {
    final log = recorder();
    final error = StateError('database not open');
    final before = AppLog.referenceOf(error);

    await log.clear();
    final after = AppLog.referenceOf(error);
    expect(after, isNot(before));
    expect(AppLog.referenceOf(error), equals(after));
    final entries = await log.read();
    expect(entries.where((e) => e.reference == after), hasLength(1));
    expect(entries.where((e) => e.reference == before), isEmpty);
  });

  test('switched off, it stops writing and keeps what it has', () async {
    final log = recorder();
    AppLog.sync('sync.done');
    await log.apply(const AppLogSettings());
    AppLog.sync('sync.offline');

    expect((await log.read()).map((e) => e.event), equals(['sync.done']));
  });
}

/// Files whose delete fails while [fails] — a segment pruned by another engine in
/// the same moment, say.
class _FailingDelete extends MemoryLogFiles {
  bool fails = false;

  @override
  Future<void> delete(String segment) async {
    if (fails) throw const FileSystemException('gone');
    await super.delete(segment);
  }
}

Future<List<String>> _lines(MemoryLogFiles files) async => [
  for (final segment in await files.list())
    ...(await files.read(segment.name)).split('\n').where((l) => l.isNotEmpty),
];
