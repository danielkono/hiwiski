import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// **Reminders on Android ring on the minute without a setting.** Declared only as
/// SCHEDULE_EXACT_ALARM, an exact alarm needed "Alarms & reminders" allowed by hand
/// from Android 14 on, and until then Android spread a reminder over up to an hour.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();

  test('a calendar takes its exact alarms with the install', () {
    expect(
      manifest,
      contains(
        '<uses-permission android:name="android.permission.USE_EXACT_ALARM"/>',
      ),
    );
  });

  // Both from Android 13 on, the member would be asked for one the app already has.
  test('the permission to ask for is left to the versions before', () {
    expect(
      RegExp(
        r'android\.permission\.SCHEDULE_EXACT_ALARM"\s+android:maxSdkVersion="32"',
      ).hasMatch(manifest),
      isTrue,
    );
  });
}
