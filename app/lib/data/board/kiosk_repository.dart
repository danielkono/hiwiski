import 'dart:async';
import 'dart:convert';

import '../../core/api/generated/export.dart';
import '../../core/api/hiwiski_api.dart';
import '../../core/common/wire.dart';
import '../../core/db/hiwiski_database.dart';
import '../../core/sync/event_stream.dart';
import '../../core/sync/outbox.dart';
import '../../core/sync/sync_engine.dart';
import '../../core/sync/tile_mirror.dart';
import '../../core/api/hiwiski_failure.dart';
import '../../domain/common/item_ref.dart';

/// The dashboard on a wall tablet: a board fetched by its token, without a session
/// — over REST, not through the sync, because the tablet has no member.
///
/// **What it ticks off goes back under the same address**, in the board owner's name
/// and no further than the board's pinboard shows ([push]): the tablet writes its
/// database as every device does (`LocalWrites`), and the board's address takes the
/// place of the sync.
class KioskRepository {
  KioskRepository(this._api, this._tiles) : _outbox = Outbox(_tiles);

  final HiwiskiApi _api;

  /// What the tiles read: the board's content, apart from this device's own data.
  final HiwiskiDatabase _tiles;
  final Outbox _outbox;

  Future<BoardView> publicBoard(String token) =>
      HiwiskiApi.run(() => _api.dashboard.getPublicBoard(token: token));

  /// The content last fetched, put back when a tick could not be sent.
  BoardContent? _shown;

  /// Fetches what the board's tiles show — in its owner's name — and puts it in place
  /// of what the tiles showed before.
  ///
  /// The tiles read the same providers as everywhere else. Without this they read the
  /// database of whoever was signed in on the device: on a wall tablet without a
  /// sign-in every data tile was empty, in a browser with someone's session it showed
  /// theirs.
  Future<void> refreshTiles(String token) async {
    final sends = _sends;
    final content = await HiwiskiApi.run(
      () => _api.dashboard.getPublicBoardContent(token: token),
    );
    // Asked for before a tick arrived at the server, it shows the box as it was: put
    // in place, the next tap sent the same tick again. The load after the send
    // brings what the server made of it.
    if (sends != _sends) return;
    await _show(content);
  }

  /// How many changes have arrived at the server — what tells a content that was
  /// asked for before one of them.
  int _sends = 0;

  /// Puts [content] in place — unless the tablet has a change waiting to go: content
  /// fetched before it arrived would take it back, and with it the queue. The load
  /// after the send brings what the server made of it. [force] puts it back all the
  /// same, the queue with it: a send that could not go out.
  Future<void> _show(BoardContent content, {bool force = false}) async {
    _shown = content;
    for (final item in content.items) {
      _seen(item.entityId, item.version);
    }
    if (!force && (await _outbox.pending(limit: 1)).isNotEmpty) return;
    await replaceTiles(
      _tiles,
      content.items,
      members: content.members ?? const [],
    );
    _levels = {
      for (final entry in content.access ?? const <BoardItemAccess>[])
        _key(ItemRef(entry.itemType, entry.itemId)): entry.level,
    };
    _levelsChanged.add(null);
  }

  // --- What the board may do --------------------------------------------------

  Map<String, AccessLevel> _levels = const {};
  bool _readOnly = false;
  final _levelsChanged = StreamController<void>.broadcast();

  static String _key(ItemRef target) => '${target.type}/${target.id}';

  /// What the board may do with [target]: tick it off where the server said so, and
  /// only read everything else — and everything while it is [setReadOnly].
  Stream<AccessLevel?> watchLevel(ItemRef target) async* {
    AccessLevel levelNow() =>
        _readOnly ? .read : _levels[_key(target)] ?? .read;
    yield levelNow();
    await for (final _ in _levelsChanged.stream) {
      yield levelNow();
    }
  }

  /// Nothing can be ticked off while the server is out of reach: a tick would have to
  /// wait on a tablet nobody watches, and nobody would learn that it never arrived.
  void setReadOnly({required bool readOnly}) {
    if (readOnly == _readOnly) return;
    _readOnly = readOnly;
    _levelsChanged.add(null);
  }

  // --- Ticking off --------------------------------------------------------------

  final _written = StreamController<void>.broadcast();

  /// A signal after every change the tablet made: the board sends it then ([push]).
  Stream<void> get written => _written.stream;

  /// What the tablet's own writes nudge instead of a sync engine.
  late final SyncTrigger trigger = _Written(_written);

  /// The newest version the tablet knows of each item — from the content and from
  /// the answers to its own sends.
  final _versions = <String, int>{};

  void _seen(String entityId, int? version) {
    if (version == null) return;
    final known = _versions[entityId];
    if (known == null || version > known) _versions[entityId] = version;
  }

  /// Sends what the tablet ticked off under the board's address — whether anything
  /// was waiting to go.
  ///
  /// **One change at a time, each built on the newest version the tablet knows.** A
  /// phone's push is spared a conflict with its own earlier change of the same field
  /// — the server knows the device. The address has no device: a card moved twice, or
  /// moved while the board was still loading after the last move, carried the
  /// version from before and lost against the tablet's own first move, silently; the
  /// card jumped back. What the tablet sends, it sends on top of what it last saw and
  /// sent itself — someone else's change since still wins, field by field.
  ///
  /// Every mutation leaves the queue with its answer, applied or not: what the board
  /// shows next is the server's state, which the load after the send brings. Out of
  /// reach, the content shown before the tick is put back — the tick did not happen,
  /// and the board says it cannot tick off now — and the failure goes to the caller.
  Future<bool> push(String token) async {
    final entries = await _outbox.pending(limit: _batch);
    if (entries.isEmpty) return false;
    for (final entry in entries) {
      final known = _versions[entry.entityId];
      final base = entry.baseVersion;
      final mutation = Mutation(
        mutationId: entry.mutationId,
        entityType: entry.entityType,
        entityId: entry.entityId,
        op: entry.op == SyncOps.delete ? MutationOp.delete : MutationOp.upsert,
        containerType: entry.containerType,
        containerId: entry.containerId,
        baseVersion: base == null || known == null || known < base
            ? base
            : known,
        fields: jsonDecode(entry.fields) as Map<String, dynamic>,
      );
      final PushResponse response;
      try {
        response = await HiwiskiApi.run(
          () => _api.dashboard.pushToBoard(
            token: token,
            body: BoardPush(mutations: [mutation]),
          ),
        );
      } on HiwiskiFailure {
        if (_shown case final shown?) await _show(shown, force: true);
        rethrow;
      }
      for (final result in response.results) {
        _seen(entry.entityId, result.version);
      }
      _sends++;
      await _outbox.remove(entry.mutationId);
    }
    return true;
  }

  /// More than a hand ticks off at once, fewer than a push takes.
  static const _batch = 50;

  /// A signal whenever the board changes.
  ///
  /// Listening fetches a ticket and opens the event stream; cancelling closes it. A
  /// ticket the server refuses arrives as the stream's error.
  Stream<int> changes(String token) {
    EventStream? stream;
    StreamSubscription<int>? signals;
    // Cancelled while the ticket was on its way: `isClosed` does not say so, and the
    // stream that connected afterwards was never closed.
    bool cancelled = false;
    late final StreamController<int> controller;
    Future<void> connect() async {
      try {
        final ticket = await HiwiskiApi.run(
          () => _api.dashboard.createDashboardTicket(token: token),
        );
        if (cancelled || controller.isClosed) return;
        final events = stream = EventStream();
        signals = events
            .connect(baseUrl: _api.baseUrl, ticket: ticket.ticket)
            .listen(
              controller.add,
              // The server ended the stream because the address opens nothing any
              // more — regenerated, or the board is gone: said as what loading the
              // board would answer now.
              onError: (Object error) => controller.addError(
                error is StreamRevoked
                    ? const HiwiskiFailure(
                        code: FailureCodes.dashboardBoardNotFound,
                        status: 404,
                      )
                    : error,
              ),
              onDone: controller.close,
            );
      } catch (error, stackTrace) {
        controller.addError(error, stackTrace);
        await controller.close();
      }
    }

    controller = StreamController<int>(
      onListen: () => unawaited(connect()),
      onCancel: () async {
        cancelled = true;
        await signals?.cancel();
        stream?.close();
      },
    );
    return controller.stream;
  }
}

/// The tablet's writes call for a send, as a device's call for a sync run.
class _Written implements SyncTrigger {
  _Written(this._signal);

  final StreamController<void> _signal;

  @override
  Future<void> syncNow() async => _signal.add(null);
}
