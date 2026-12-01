import 'package:flutter/widgets.dart';

import '../../features/wiki/pinboard/view/pinboard_on_board.dart';

/// The pinboard a board shows instead of its tiles — on the start page and on the
/// wall tablet.
///
/// Here because the board's screens know no wiki screen, and `core/routing` is where
/// the features' screens are put together — as a link's preview shows another
/// feature's item (`ItemPreview`).
class BoardPinboard extends StatelessWidget {
  const BoardPinboard({super.key, required this.pageId, this.kiosk = false});

  final String pageId;

  /// On the wall tablet, which shows no animations.
  final bool kiosk;

  @override
  Widget build(BuildContext context) =>
      PinboardOnBoard(pageId: pageId, kiosk: kiosk);
}
