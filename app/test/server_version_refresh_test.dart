import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/data/preferences/preferences_store.dart';
import 'package:hiwiski/data/session/session_repository.dart';
import 'package:hiwiski/data/session/session_store.dart';
import 'package:hiwiski/domain/session/session_state.dart';

/// **A running app learns the server's new version.** An update restarts the server
/// under it; it kept showing the version it started with — in "About", and in the
/// note about an older server — until it was started again.
void main() {
  test('asked again, the handshake carries the new version', () async {
    final server = _Server('2026.1.15');
    final store = SessionStore(
      repository: server,
      preferences: _NoPreferences(),
      sync: _NoSync(),
      reminders: _NoReminders(),
      dropImages: () {},
      initial: SessionState(stage: .signedIn, handshake: server.handshakeNow()),
    );
    addTearDown(store.dispose);

    server.version = '2026.1.16';
    await store.refreshHandshake();

    expect(store.value.handshake?.serverVersion, equals('2026.1.16'));
    expect(store.value.stage, equals(SessionStage.signedIn));
  });

  test('an unreachable server leaves the handshake as it was', () async {
    final server = _Server('2026.1.15');
    final store = SessionStore(
      repository: server,
      preferences: _NoPreferences(),
      sync: _NoSync(),
      reminders: _NoReminders(),
      dropImages: () {},
      initial: SessionState(stage: .signedIn, handshake: server.handshakeNow()),
    );
    addTearDown(store.dispose);

    server.down = true;
    await store.refreshHandshake();

    expect(store.value.handshake?.serverVersion, equals('2026.1.15'));
  });
}

class _Server implements SessionRepository {
  _Server(this.version);

  String version;
  bool down = false;

  Handshake handshakeNow() => .new(
    apiVersion: 'v1',
    serverVersion: version,
    minClientVersion: '2026.1.0',
    setupCompleted: true,
    cleartext: false,
  );

  @override
  Future<Handshake> handshake() async {
    if (down) throw StateError('unreachable');
    return handshakeNow();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoPreferences implements PreferencesStore {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoSync implements SessionSync {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoReminders implements SessionReminders {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
