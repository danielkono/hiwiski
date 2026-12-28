import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../app/repositories.dart';
import '../../../app/stores.dart';
import '../../../domain/board/board_items.dart';

part 'start_view_model.g.dart';

/// The start board: the member's own tiles or pinboard, greeted by name. Set up on a
/// screen of its own (`StartSetupViewModel`).
@immutable
class const StartState({
  required final Board board,
  required final List<BoardWidget> widgets,

  /// Whom to greet.
  required final String name,
});

@riverpod
Stream<List<Board>> _boards(Ref ref) =>
    ref.watch(boardRepositoryProvider).watchBoards();

@riverpod
Stream<List<BoardWidget>> _widgets(Ref ref, String boardId) =>
    ref.watch(boardRepositoryProvider).watchWidgets(boardId);

@riverpod
class StartViewModel extends _$StartViewModel {
  @override
  Future<StartState> build() async {
    final name = ref.watch(
      sessionProvider.select((s) => s.member?.displayName ?? ''),
    );
    final answered = ref.watch(syncStatusProvider.select((s) => s.answered));
    final perDevice = ref.watch(
      sessionProvider.select(
        (s) => startPagePerDevice(s.handshake?.serverVersion),
      ),
    );
    final repository = ref.watch(boardRepositoryProvider);
    // This device's own: each device has a start page of its own — where the
    // server keeps one for each.
    final board = await repository.startOf(
      await ref.watch(_boardsProvider.future),
      answered: answered,
      perDevice: perDevice,
    );
    // Too early to tell: rebuilt as soon as the sync answers or the board arrives.
    if (board == null) return Completer<StartState>().future;
    return StartState(
      board: board,
      widgets: await ref.watch(_widgetsProvider(board.id).future),
      name: name,
    );
  }
}
