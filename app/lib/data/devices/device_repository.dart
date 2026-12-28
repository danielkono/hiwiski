import '../../core/api/generated/export.dart';
import '../../core/api/hiwiski_api.dart';
import '../query.dart';

/// The signed-in devices of the member — over REST.
class DeviceRepository {
  DeviceRepository(this._api);

  final HiwiskiApi _api;

  late final _devices = Query<String, List<Device>>(
    (_) => devices(),
    keep: true,
  );

  /// The list while it is shown — the one from last time at once, offline too, and
  /// fetched anew each time it is shown. Kept for the session and never asked
  /// again, it said "synced 3 hours ago" for the device in use, and for every other
  /// device what was true when the list was first opened.
  Stream<List<Device>> watchDevices() {
    _devices.refresh();
    return _devices.watch('');
  }

  /// After every sync: the devices' last contact and waiting changes have moved on.
  void refresh() => _devices.refresh();

  Future<List<Device>> devices() async =>
      (await HiwiskiApi.run(() => _api.devices.listDevices())).devices;

  /// Locks the device out at once: its token is dead from now on.
  Future<void> revoke(String id) async {
    await HiwiskiApi.run(() => _api.devices.revokeDevice(id: id));
    _devices.refresh();
  }
}
