import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/common/app_log.dart';
import '../core/common/build_flavor.dart';
import '../core/db/hiwiski_database.dart';
import '../core/platform/app_version.dart';
import '../core/platform/device_description.dart';
import '../core/storage/app_log_recorder.dart';
import '../core/storage/local_settings.dart';
import '../core/storage/log_files.dart';

/// Opens this engine's app log and attaches it, before anything else runs: what
/// fails at the start is what the log is for. The demo keeps nothing, and so has none.
///
/// Opened even while it records nothing — switched on later in the running app, it
/// writes from then on.
Future<AppLogRecorder> openAppLog(
  LocalSettings settings, {
  required LogEngine engine,
  String? timeZone,
}) async {
  if (BuildFlavor.demo) return AppLogRecorder.off();
  LogFiles files;
  try {
    files = await openLogFiles();
  } on Object catch (error) {
    // Without its folder the log lives in memory: still there to look at while the
    // app runs.
    debugPrint('hiwiski: app log folder unavailable: ${error.runtimeType}');
    files = MemoryLogFiles();
  }
  final recorder = AppLogRecorder(
    files: files,
    engine: engine,
    settings: settings.appLog,
  );
  AppLog.attach(recorder);
  // Waited for only when the log records: otherwise the first frame would wait for
  // the device's model for nothing. Switched on later, it is there by then.
  final header = _header(timeZone: timeZone);
  if (recorder.settings.enabled) {
    recorder.header = await header;
  } else {
    unawaited(header.then((fields) => recorder.header = fields));
  }
  await recorder.open();
  return recorder;
}

/// What the app is and runs on, at the top of every start's entries.
Future<Map<String, Object?>> _header({String? timeZone}) async {
  final (version, device) = await (
    appVersion().then<({String version, String build})?>(
      (value) => value,
      onError: (Object _) => null,
    ),
    DeviceDescription.model().then<({String model, String system})?>(
      (value) => value,
      onError: (Object _) => null,
    ),
  ).wait;
  return {
    _version: version?.version,
    _build: version?.build,
    _mode: switch ((kReleaseMode, kProfileMode)) {
      (true, _) => _release,
      (_, true) => _profile,
      _ => _debug,
    },
    _platform: defaultTargetPlatform,
    _system: device?.system,
    _model: device?.model,
    _locale: PlatformDispatcher.instance.locale.toLanguageTag(),
    _timeZone: ?timeZone,
    _schema: HiwiskiDatabase.currentSchema,
  };
}

const _version = 'version';
const _build = 'build';
const _mode = 'mode';
const _release = 'release';
const _profile = 'profile';
const _debug = 'debug';
const _platform = 'platform';
const _system = 'system';
const _model = 'model';
const _locale = 'locale';
const _timeZone = 'timeZone';
const _schema = 'schema';

/// What nobody caught: an error while building, laying out or painting, and an
/// asynchronous one that reached the zone. Each still goes where it went before —
/// the console, the red screen in a debug build.
void recordUncaughtErrors() {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    AppLog.error(_flutterError, details.exception, details.stack, {
      _library: details.library,
    });
    previous?.call(details);
  };
  final dispatcher = PlatformDispatcher.instance;
  final previousUncaught = dispatcher.onError;
  dispatcher.onError = (error, stack) {
    AppLog.error(_uncaughtError, error, stack);
    return previousUncaught?.call(error, stack) ?? false;
  };
}

const _flutterError = 'flutter error';
const _uncaughtError = 'uncaught error';
const _library = 'library';

/// The dialogs, sheets and menus opened above a page — by their kind: what one
/// shows is content.
class AppLogPopups extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) AppLog.action(_opened, {_type: route.runtimeType});
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) AppLog.action(_closed, {_type: route.runtimeType});
  }

  static const _opened = 'dialog.opened';
  static const _closed = 'dialog.closed';
  static const _type = 'type';
}
