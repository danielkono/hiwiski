import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/core/api/hiwiski_failure.dart';
import 'package:hiwiski/data/preferences/preferences_store.dart';
import 'package:hiwiski/data/session/session_repository.dart';
import 'package:hiwiski/data/session/session_store.dart';
import 'package:hiwiski/domain/session/session_state.dart';

/// **A server set up meanwhile from another device lets the wizard go.** Opened
/// before the setup, the app stayed in the wizard with no way back, and running it
/// to the end only said "This server is already set up".
void main() {
  SessionStore store(_Server server) => .new(
    repository: server,
    preferences: _NoPreferences(),
    sync: _NoSync(),
    reminders: _NoReminders(),
    dropImages: () {},
    initial: SessionState(
      stage: .setupRequired,
      handshake: _handshake(setUp: false),
    ),
  );

  test('the setup at its end goes on to the sign-in', () async {
    final server = _Server();
    final session = store(server);
    addTearDown(session.dispose);

    await expectLater(
      session.runSetup(_request),
      throwsA(
        isA<HiwiskiFailure>().having(
          (failure) => failure.code,
          'code',
          FailureCodes.setupAlreadyCompleted,
        ),
      ),
    );

    expect(session.value.stage, equals(SessionStage.signedOut));
  });

  test('so does the code checked at its start', () async {
    final server = _Server();
    final session = store(server);
    addTearDown(session.dispose);

    await expectLater(
      session.checkSetupCode('ABCD-EFGH'),
      throwsA(isA<HiwiskiFailure>()),
    );

    expect(session.value.stage, equals(SessionStage.signedOut));
  });
}

Handshake _handshake({required bool setUp}) => .new(
  apiVersion: 'v1',
  serverVersion: '2026.1.16',
  minClientVersion: '2026.1.0',
  setupCompleted: setUp,
  cleartext: false,
);

const _request = SetupRequest(
  familyName: 'Berger',
  timezone: 'Europe/Berlin',
  admin: SetupAdmin(
    displayName: 'Anna',
    username: 'anna',
    password: 'a-long-password',
  ),
  device: DeviceRegistration(deviceName: 'Phone', platform: .android),
);

/// Set up from another device a moment ago.
class _Server implements SessionRepository {
  static const _done = HiwiskiFailure(
    code: FailureCodes.setupAlreadyCompleted,
    status: 409,
  );

  @override
  Member? get localMember => null;

  @override
  Future<SignedIn> runSetup(SetupRequest request) async => throw _done;

  @override
  Future<void> checkSetupCode(String setupCode) async => throw _done;

  @override
  Future<Handshake> handshake() async => _handshake(setUp: true);

  @override
  Future<bool> hasToken() async => false;

  @override
  Future<void> remember(Session? session, [Handshake? handshake]) async {}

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
