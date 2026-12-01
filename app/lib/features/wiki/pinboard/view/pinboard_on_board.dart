import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/common/wire.dart';
import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/hiwiski_metrics.dart';
import '../../../../core/theme/hiwiski_symbols.dart';
import '../../../../core/theme/hiwiski_tokens.dart';
import '../../../../core/ui/board_reading.dart';
import '../../../../core/ui/states.dart';
import '../../../../domain/wiki/markdown_editing.dart';
import '../../view/pinboard/pinboard_members.dart';
import '../pinboard_view_model.dart';
import 'pinboard_camera.dart';
import 'pinboard_canvas.dart';
import 'pinboard_keys.dart';
import 'pinboard_open.dart';

/// A pinboard shown on a board — the start page, or the wall tablet — instead of the
/// board's tiles.
///
/// It opens with the whole map in view and is moved and zoomed freely; the button in
/// the corner brings the whole map back, as "Show everything" does on the pinboard's
/// own page. Nothing on it is edited.
///
/// - **On the start page** it is read as on the pinboard's own page: a link leads to
///   its target, a picture opens large, a calendar's event opens, the boxes of a note
///   and of its lists tick, cards move.
/// - **On the wall tablet** nothing opens and no text changes ([BoardReading]): it has
///   no way back from a page nobody closes. Its lists' boxes tick and its cards move;
///   a note's boxes and a tap on a link do nothing.
class PinboardOnBoard extends ConsumerStatefulWidget {
  const PinboardOnBoard({super.key, required this.pageId, this.kiosk = false});

  final String pageId;

  /// On the wall tablet: nothing opens, and the camera jumps rather than glides —
  /// the kiosk shows no animations.
  final bool kiosk;

  @override
  ConsumerState<PinboardOnBoard> createState() => _PinboardOnBoardState();
}

class _PinboardOnBoardState extends ConsumerState<PinboardOnBoard> {
  final _camera = PinboardCamera();

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  /// Opened centred: the whole map in view, never larger than it is.
  void _ready() {
    final state = ref.read(pinboardViewModelProvider(widget.pageId)).value;
    if (state != null) _camera.fit(state.map.bounds);
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return ref
        .watch(pinboardViewModelProvider(widget.pageId))
        .when(
          skipLoadingOnReload: true,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _Notice(message: l.pinboardBoardGone),
          data: (state) {
            // Gone, out of sight, archived or no pinboard any more: the board was set
            // up to show it, so it says so rather than showing the tiles instead.
            if (state == null ||
                state.page.archivedAt != null ||
                state.page.kind != PageKinds.pinboard) {
              return _Notice(message: l.pinboardBoardGone);
            }
            final safe = MediaQuery.paddingOf(context);
            final kiosk = widget.kiosk;
            final board = Stack(
              children: [
                Positioned.fill(
                  child: PinboardMembers(
                    members: state.members,
                    child: PinboardCanvas(
                      key: PinboardKeys.canvas,
                      state: state,
                      camera: _camera,
                      editing: false,
                      selection: null,
                      found: const {},
                      // Nothing is selected or changed on a board; read on the
                      // start page, an element opens as on the pinboard itself.
                      onSelect: (_) {},
                      onOpen: kiosk
                          ? (_) {}
                          : (node) => unawaited(
                              openPinboardElement(context, ref, state, node),
                            ),
                      onToggleTask: kiosk
                          ? null
                          : (node, task) => unawaited(
                              ref
                                  .read(
                                    pinboardViewModelProvider(widget.pageId)
                                        .notifier,
                                  )
                                  .setText(node, toggleTask(node.text, task)),
                            ),
                      onMove: (_) {},
                      onResize: (_, _) {},
                      onRotate: (_, _) {},
                      onConnect: (_, _) {},
                      onDrop: (_, _) {},
                      onReady: _ready,
                    ),
                  ),
                ),
                if (state.map.isEmpty)
                  IgnorePointer(
                    child: Center(
                      child: Padding(
                        padding: const .all(HiwiskiMetrics.space24),
                        child: Text(
                          l.pinboardEmpty,
                          textAlign: .center,
                          style: context.texts.bodyMedium?.copyWith(
                            color: context.scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: safe.right + HiwiskiMetrics.space16,
                  bottom: safe.bottom + HiwiskiMetrics.space16,
                  child: IconButton.filledTonal(
                    key: PinboardKeys.boardFit,
                    tooltip: l.pinboardFit,
                    icon: const Icon(HiwiskiSymbols.fitScreen),
                    onPressed: () =>
                        _camera.fit(state.map.bounds, glide: !kiosk),
                  ),
                ),
              ],
            );
            return kiosk ? BoardReading(child: board) : board;
          },
        );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const .all(HiwiskiMetrics.space32),
      child: EmptyState(icon: HiwiskiSymbols.hub, message: message),
    ),
  );
}
