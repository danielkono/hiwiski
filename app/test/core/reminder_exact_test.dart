import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/platform/reminder_scheduler.dart';
import 'package:hiwiski/core/platform/reminder_scheduler_io.dart';
import 'package:timezone/data/latest.dart' as tz;

/// **On Android a reminder rings on time where the system allows it.** An inexact
/// alarm lay in a window of up to an hour: "at start" rang well into the event, or
/// not at all once the app had been ended.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUpAll(tz.initializeTimeZones);

  /// The modes the reminders were scheduled with, given whether the system grants
  /// exact alarms.
  Future<List<Object?>> scheduled({required bool? exact}) async {
    final modes = <Object?>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'canScheduleExactNotifications':
          return exact;
        case 'zonedSchedule':
          final arguments = call.arguments as Map<Object?, Object?>;
          final specifics =
              arguments['platformSpecifics'] as Map<Object?, Object?>;
          modes.add(specifics['scheduleMode']);
          return null;
        case 'initialize' || 'requestNotificationsPermission':
          return true;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    debugDefaultTargetPlatformOverride = .android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    AndroidFlutterLocalNotificationsPlugin.registerWith();

    final scheduler = LocalNotificationScheduler();
    await scheduler.initialize('Europe/Berlin');
    await scheduler.replaceAll([
      PendingReminder(
        id: 1,
        title: 'Elternabend',
        body: 'Heute 19:00',
        when: DateTime.now().add(const Duration(hours: 2)),
        payload: 'event',
      ),
    ]);
    return modes;
  }

  test('with exact alarms granted, a reminder is exact', () async {
    expect(
      await scheduled(exact: true),
      equals([AndroidScheduleMode.exactAllowWhileIdle.name]),
    );
  });

  test('without them it stays inexact rather than refused', () async {
    expect(
      await scheduled(exact: false),
      equals([AndroidScheduleMode.inexactAllowWhileIdle.name]),
    );
    expect(
      await scheduled(exact: null),
      equals([AndroidScheduleMode.inexactAllowWhileIdle.name]),
    );
  });
}
