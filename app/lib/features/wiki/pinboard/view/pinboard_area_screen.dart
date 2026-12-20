import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/shell/breakpoints.dart';
import '../../../../core/theme/hiwiski_metrics.dart';
import '../../../../core/theme/hiwiski_tokens.dart';
import '../../../../core/ui/hiwiski_page.dart';
import '../../../../core/ui/page_header.dart';
import 'pinboard_camera.dart';
import 'pinboard_keys.dart';
import 'pinboard_on_board.dart';

/// Choosing the part of a pinboard a board opens on: the pinboard as the board shows
/// it, moved and zoomed until the part fills the screen — "Use" takes exactly what is
/// in view. Pops with that part, in the map's units; with nothing when left without.
///
/// With [over], the header the board lays over its pinboard — the start page's
/// greeting —, the pinboard runs under that header as it does there, and the part is
/// what is seen below it. Chosen under a header of its own instead, the part filled
/// another space than the start page's, and where it would come to lie was a guess.
///
/// It opens on the part chosen before, or on the whole map. Nothing on it opens: a
/// tap meant to move the map would lead away from it.
class PinboardAreaScreen extends StatefulWidget {
  const PinboardAreaScreen({
    super.key,
    required this.pageId,
    this.area,
    this.over,
  });

  final String pageId;

  /// The part chosen before; `null`: none yet.
  final Rect? area;

  /// What the board's header says over the pinboard; `null`: nothing lies over it.
  final ({String title, String kicker})? over;

  @override
  State<PinboardAreaScreen> createState() => _PinboardAreaScreenState();
}

class _PinboardAreaScreenState extends State<PinboardAreaScreen> {
  final _camera = PinboardCamera();

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final board = PinboardOnBoard(
      pageId: widget.pageId,
      area: widget.area,
      choosing: true,
      camera: _camera,
    );
    if (widget.over case final over?) {
      return HiwiskiPage(
        header: _SeenHeader(title: over.title, kicker: over.kicker),
        bodyUnderHeader: true,
        body: Stack(
          children: [
            Positioned.fill(child: board),
            // Over the pinboard, not beside it: the pinboard has the room it has on
            // the board, and its button in the corner stays free.
            Positioned(
              left: HiwiskiMetrics.space16,
              right:
                  HiwiskiMetrics.space16 +
                  HiwiskiMetrics.iconButtonSize +
                  HiwiskiMetrics.space8,
              bottom:
                  MediaQuery.paddingOf(context).bottom + HiwiskiMetrics.space16,
              child: Align(
                alignment: .bottomLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: HiwiskiMetrics.pinboardAreaBarWidth,
                  ),
                  child: _Choosing(
                    hint: l.boardPinboardAreaHintStart,
                    take: _Take(camera: _camera),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return HiwiskiPage(
      header: PageHeader(
        title: l.boardPinboardAreaChoose,
        onBack: () => Navigator.of(context).pop(),
        trailing: [_Take(camera: _camera)],
      ),
      body: Column(
        crossAxisAlignment: .stretch,
        children: [
          Padding(
            padding: Breakpoint.of(context).pagePadding
                .copyWith(top: 0, bottom: HiwiskiMetrics.space8),
            child: Text(
              l.boardPinboardAreaHint,
              style: context.texts.bodySmall?.copyWith(
                color: context.scheme.onSurfaceVariant,
              ),
            ),
          ),
          // Below the header, not under it: what is in view is exactly what the
          // board will show.
          Expanded(child: ClipRect(child: board)),
        ],
      ),
    );
  }
}

/// The board's header as it lies over the pinboard there, only to be seen: its
/// search and its avatar lead nowhere from here.
class _SeenHeader extends PageHeader {
  const _SeenHeader({required super.title, required super.kicker});

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: ExcludeFocus(child: super.build(context)));
}

/// What is said and done while the part is chosen under the board's header: what to
/// do, and leaving with the part or without it.
class _Choosing extends StatelessWidget {
  const _Choosing({required this.hint, required this.take});

  final String hint;
  final Widget take;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Material(
      color: context.scheme.surfaceContainerHigh,
      elevation: HiwiskiMetrics.elevationMenu,
      borderRadius: const .all(.circular(HiwiskiMetrics.radiusCard)),
      child: Padding(
        padding: const .fromLTRB(
          HiwiskiMetrics.space16,
          HiwiskiMetrics.space12,
          HiwiskiMetrics.space12,
          HiwiskiMetrics.space8,
        ),
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            Text(hint, style: context.texts.bodySmall),
            const SizedBox(height: HiwiskiMetrics.space8),
            Wrap(
              alignment: .end,
              spacing: HiwiskiMetrics.space8,
              children: [
                TextButton(
                  key: PinboardKeys.areaCancel,
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l.actionCancel),
                ),
                take,
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "Use": takes what is seen — only once the map is in view: before, there is
/// nothing to take.
class _Take extends StatelessWidget {
  const _Take({required this.camera});

  final PinboardCamera camera;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: camera,
    builder: (context, _) => FilledButton(
      key: PinboardKeys.areaTake,
      onPressed: camera.placed
          ? () => Navigator.of(context).pop(camera.shown)
          : null,
      child: Text(L.of(context).boardPinboardAreaTake),
    ),
  );
}
