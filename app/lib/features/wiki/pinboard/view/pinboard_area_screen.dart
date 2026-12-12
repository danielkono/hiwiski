import 'package:flutter/material.dart';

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
/// It opens on the part chosen before, or on the whole map. Nothing on it opens: a
/// tap meant to move the map would lead away from it.
class PinboardAreaScreen extends StatefulWidget {
  const PinboardAreaScreen({super.key, required this.pageId, this.area});

  final String pageId;

  /// The part chosen before; `null`: none yet.
  final Rect? area;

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
    return HiwiskiPage(
      header: PageHeader(
        title: l.boardPinboardAreaChoose,
        onBack: () => Navigator.of(context).pop(),
        trailing: [
          // Only once the map is in view: before, there is nothing to take.
          ListenableBuilder(
            listenable: _camera,
            builder: (context, _) => FilledButton(
              key: PinboardKeys.areaTake,
              onPressed: _camera.placed
                  ? () => Navigator.of(context).pop(_camera.visible)
                  : null,
              child: Text(l.boardPinboardAreaTake),
            ),
          ),
        ],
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
          Expanded(
            child: ClipRect(
              child: PinboardOnBoard(
                pageId: widget.pageId,
                area: widget.area,
                choosing: true,
                camera: _camera,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
