import 'package:material_ui/material_ui.dart';

import '../../features/wiki/pinboard/view/pinboard_area_screen.dart';
import '../../features/wiki/pinboard/view/pinboard_on_board.dart';

/// The pinboard a board shows instead of its tiles — on the start page and on the
/// wall tablet.
///
/// Here because the board's screens know no wiki screen, and `core/routing` is where
/// the features' screens are put together — as a link's preview shows another
/// feature's item (`ItemPreview`).
class BoardPinboard extends StatelessWidget {
  const BoardPinboard({
    super.key,
    required this.pageId,
    this.area,
    this.kiosk = false,
  });

  final String pageId;

  /// The part of the pinboard it opens on and its button goes back to, in the
  /// pinboard's units; `null`: the whole pinboard.
  final Rect? area;

  /// On the wall tablet, which shows no animations.
  final bool kiosk;

  @override
  Widget build(BuildContext context) =>
      PinboardOnBoard(pageId: pageId, area: area, kiosk: kiosk);
}

/// Lets the part of the pinboard [pageId] a board opens on be chosen, starting from
/// [area], the part chosen before, under [over], the header the board lays over it.
/// Completes with the part chosen, in the pinboard's units — with `null` when left
/// without one.
Future<Rect?> chooseBoardPinboardArea(
  BuildContext context, {
  required String pageId,
  Rect? area,
  ({String title, String kicker})? over,
}) => Navigator.of(context).push(
  MaterialPageRoute<Rect>(
    builder: (_) => PinboardAreaScreen(pageId: pageId, area: area, over: over),
  ),
);
