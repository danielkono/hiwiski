import 'dart:async';
import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../app/repositories.dart';
import '../../../app/stores.dart';
import '../../../domain/board/board_items.dart';
import '../../../domain/board/widget_kinds.dart';
import '../../../domain/wiki/wiki_page.dart';

part 'start_setup_view_model.g.dart';

/// Setting up the start board — under *Customise*, not on the start page itself:
/// its tiles, or a pinboard it shows instead.
@immutable
class const StartSetupState({
  required final Board board,
  required final List<BoardWidget> widgets,

  /// The pinboards the board may show instead of its tiles.
  final List<WikiPage> pinboards = const [],

  /// Whom the start page greets: its header lies over the pinboard there, and the
  /// part the pinboard opens on is chosen under it.
  final String name = '',
});

@riverpod
Stream<List<Board>> _boards(Ref ref) =>
    ref.watch(boardRepositoryProvider).watchBoards();

@riverpod
Stream<List<BoardWidget>> _widgets(Ref ref, String boardId) =>
    ref.watch(boardRepositoryProvider).watchWidgets(boardId);

@riverpod
Stream<List<WikiPage>> _pinboards(Ref ref) =>
    ref.watch(wikiRepositoryProvider).watchPinboards();

@riverpod
class StartSetupViewModel extends _$StartSetupViewModel {
  @override
  Future<StartSetupState> build() async {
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
    if (board == null) return Completer<StartSetupState>().future;
    final widgets = ref.watch(_widgetsProvider(board.id).future);
    final pinboards = ref.watch(_pinboardsProvider.future);
    return StartSetupState(
      board: board,
      widgets: await widgets,
      pinboards: await pinboards,
      name: name,
    );
  }

  /// Shows the pinboard [pageId] instead of the tiles — `null`: the tiles again.
  Future<void> setPinboard(String? pageId) async {
    final current = state.value;
    if (current == null) return;
    await ref.read(boardRepositoryProvider).setPinboard(current.board, pageId);
  }

  /// Opens the board's pinboard on [area], a part of it — `null`: on the whole
  /// pinboard.
  Future<void> setPinboardArea(Rect? area) async {
    final current = state.value;
    if (current == null) return;
    await ref
        .read(boardRepositoryProvider)
        .setPinboardArea(current.board, area);
  }

  /// A new tile of [kind], placed after the others.
  Future<void> addWidget(WidgetKind kind) async {
    final current = state.value;
    if (current == null) return;
    await ref
        .read(boardRepositoryProvider)
        .addWidget(
          board: current.board,
          kind: kind.id,
          existing: current.widgets,
        );
  }

  Future<void> deleteWidget(BoardWidget widget) =>
      ref.read(boardRepositoryProvider).deleteWidget(widget);
}
