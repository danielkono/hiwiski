import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/data/notices/notice_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What was closed survives a restart where it should, and only there.
void main() {
  late LocalSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await LocalSettings.open();
  });

  test('the demo notice is closed for the page load only', () async {
    final store = NoticeStore(settings)..dismissDemo();
    expect(store.value.demo, isTrue);

    expect(NoticeStore(settings).value.demo, isFalse);
  });

  test(
    'back online, a closed offline notice is forgotten on the device too',
    () async {
      final store = NoticeStore(settings);
      await store.dismissOffline();
      expect(NoticeStore(settings).value.offline, isTrue);

      await store.backOnline();
      expect(store.value.offline, isFalse);
      expect(NoticeStore(settings).value.offline, isFalse);
    },
  );

  test('closing one notice keeps the others closed', () async {
    final store = NoticeStore(settings)..dismissDemo();
    await store.dismissOlderServer('2026.1.15');
    await store.dismissOffline();
    await store.backOnline();

    expect(store.value.demo, isTrue);
    expect(store.value.olderServer, equals('2026.1.15'));
  });
}
