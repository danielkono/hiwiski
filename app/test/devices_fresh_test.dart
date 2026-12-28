import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/data/devices/device_repository.dart';

/// **"My devices" says when each device last synced as it is now.** The list was
/// fetched once a session and kept: the device in use read "synced 3 hours ago"
/// while it synced every few seconds.
void main() {
  test('the list is fetched anew each time it is shown', () async {
    final server = _Devices();
    final repository = DeviceRepository(_Api(server));

    final first = await repository.watchDevices().first;
    expect(first.single.lastSeenAt, equals(DateTime.utc(2026, 12, 27, 18)));

    server.seen = DateTime.utc(2026, 12, 27, 21);
    final shown = repository.watchDevices();
    // The last list at once, then the one asked for.
    final lists = await shown.take(2).toList();
    expect(
      [for (final list in lists) list.single.lastSeenAt],
      equals([DateTime.utc(2026, 12, 27, 18), DateTime.utc(2026, 12, 27, 21)]),
    );
    expect(server.asked, equals(2));
  });
}

class _Api implements HiwiskiApi {
  _Api(this.devices);

  @override
  final DevicesClient devices;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Devices implements DevicesClient {
  DateTime seen = DateTime.utc(2026, 12, 27, 18);
  int asked = 0;

  @override
  Future<DeviceList> listDevices() async {
    asked++;
    return DeviceList(
      devices: [
        Device(
          id: 'd1',
          memberId: 'anna',
          name: 'Annas iPhone',
          platform: .ios,
          createdAt: DateTime.utc(2026, 12),
          current: true,
          lastSeenAt: seen,
        ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
