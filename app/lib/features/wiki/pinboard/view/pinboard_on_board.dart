import 'dart:async';

import 'package:material_ui/material_ui.dart';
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
/// It opens on the part chosen for the board ([area]) — or with the whole map in view
/// — and is moved and zoomed freely; the button in the corner brings that part back,
/// as "Show everything" brings the whole map back on the pinboard's own page. Nothing
/// on it is edited.
///
/// - **On the start page** it is read as on the pinboard's own page: a link leads to
///   its target, a picture opens large, a calendar's event opens, the boxes of a note
///   and of its lists tick, cards move.
/// - **On the wall tablet** nothing opens and no text changes ([BoardReading]): it has
///   no way back from a page nobody closes. Its lists' boxes tick and its cards move;
///   a note's boxes and a tap on a link do nothing.
class PinboardOnBoard extends ConsumerStatefulWidget {
  const PinboardOnBoard({
    super.key,
    required this.pageId,
    this.area,
    this.kiosk = false,
    this.choosing = false,
    this.camera,
  });

  final String pageId;

  /// The part of the map it opens on and its button goes back to, in the map's
  /// units; `null`: the whole map.
  final Rect? area;

  /// On the wall tablet: nothing opens, and the camera jumps rather than glides —
  /// the kiosk shows no animations.
  final bool kiosk;

  /// While the part a board opens on is chosen: nothing opens, as on the wall
  /// tablet — a tap meant to move the map led away from it.
  final bool choosing;

  /// Where it looks, for whoever reads it — the part chosen is what it shows. Left
  /// out, it has a camera of its own.
  final PinboardCamera? camera;

  @override
  ConsumerState<PinboardOnBoard> createState() => _PinboardOnBoardState();
}

class _PinboardOnBoardState extends ConsumerState<PinboardOnBoard> {
  final _own = PinboardCamera();

  PinboardCamera get _camera => widget.camera ?? _own;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  void _ready() => _home(glide: false);

  /// The whole map in view, never larger than it is.
  void _whole({required bool glide}) {
    final state = ref.read(pinboardViewModelProvider(widget.pageId)).value;
    if (state != null) _camera.fit(state.map.bounds, glide: glide);
  }

  /// Another part chosen in the board's settings — here or on another device: the
  /// board goes there. Not for a change of the map: someone looking at a part of it
  /// stays where they are.
  @override
  void didUpdateWidget(PinboardOnBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.area != widget.area && _camera.placed) {
      _home(glide: !widget.kiosk);
    }
  }

  /// The part chosen, as large as the screen allows; without one, [_whole].
  void _home({required bool glide}) => switch (widget.area) {
    final area? => _camera.frame(area, glide: glide),
    null => _whole(glide: glide),
  };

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
            // What lies over the canvas — on the start page its header, which it runs
            // under: the part chosen and the whole map are placed below it.
            _camera.padding = safe;
            final kiosk = widget.kiosk;
            final still = kiosk || widget.choosing;
            // The button shows the whole map to choose a part from, and takes a
            // board back to the part chosen for it.
            final whole = widget.area == null || widget.choosing;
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
                      onOpen: still
                          ? (_) {}
                          : (node) => unawaited(
                              openPinboardElement(context, ref, state, node),
                            ),
                      onToggleTask: still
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
                    tooltip: whole ? l.pinboardFit : l.pinboardBoardArea,
                    icon: const Icon(HiwiskiSymbols.fitScreen),
                    onPressed: whole
                        ? () => _whole(glide: !kiosk)
                        : () => _home(glide: !kiosk),
                  ),
                ),
              ],
            );
            return still ? BoardReading(child: board) : board;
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
