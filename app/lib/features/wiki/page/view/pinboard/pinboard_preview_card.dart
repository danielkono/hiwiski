import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/generated/app_localizations.dart';
import '../../../../../core/routing/item_navigation.dart';
import '../../../../../core/theme/hiwiski_metrics.dart';
import '../../../../../core/theme/hiwiski_symbols.dart';
import '../../../../../core/theme/hiwiski_tokens.dart';
import '../../../../../domain/wiki/wiki_page.dart';
import '../../../view/pinboard/pinboard_members.dart';
import '../../../view/pinboard/pinboard_scene.dart';
import '../../page_view_model.dart';

/// The pinboard below a page's text, as a picture: the whole canvas fitted into a
/// card, nothing on it to tap. A tap on the card — or its "Full screen" button, as on
/// a picture — opens the canvas, where it is moved around and edited.
class PinboardPreviewCard extends StatefulWidget {
  const PinboardPreviewCard({
    super.key,
    required this.page,
    required this.state,
  });

  final WikiPage page;
  final PageState state;

  @override
  State<PinboardPreviewCard> createState() => _PinboardPreviewCardState();
}

class _PinboardPreviewCardState extends State<PinboardPreviewCard> {
  final _card = GlobalKey();
  final _scene = GlobalKey();

  /// The part of the map the card shows now.
  Rect _area = .zero;

  /// Full screen, growing out of the card — for placing elements with [editing].
  void _open({bool editing = false}) {
    // The route answers nothing here.
    openPinboard(
      context,
      pageId: widget.page.id,
      from: _place,
      editing: editing,
    ).ignore();
  }

  /// Where the card is and shows the map — asked in every frame of the way out and
  /// back, so it is where the card is then, with the map as it is then.
  PinboardPreviewPlace? _place() {
    final card = _rectOf(_card);
    if (card == null) return null;
    final drawn = _rectOf(_scene);
    return (
      card: card,
      map: drawn == null ? null : (scene: _area, drawn: drawn),
    );
  }

  /// Where on the screen [key]'s box is drawn.
  static Rect? _rectOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final scheme = Theme.of(context).colorScheme;
    final state = widget.state;
    final map = state.pinboard;
    final area = PinboardScene.areaOf(map);
    _area = area;
    return Padding(
      padding: const .only(top: HiwiskiMetrics.space20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = map.isEmpty
              ? HiwiskiMetrics.pinboardPreviewMinHeight
              : (width * area.height / area.width).clamp(
                  HiwiskiMetrics.pinboardPreviewMinHeight,
                  HiwiskiMetrics.pinboardPreviewMaxHeight,
                );
          // The scale the map is fitted at inside the card's padding: its pictures
          // are loaded as small as they are seen here — the server's previews, not
          // the photos.
          const inset = 2 * HiwiskiMetrics.space12;
          final fitted = math.min(
            (width - inset) / area.width,
            (height - inset) / area.height,
          );
          return Material(
            key: _card,
            color: scheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: const .all(.circular(HiwiskiMetrics.radiusCard)),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            clipBehavior: .antiAlias,
            child: InkWell(
              onTap: _open,
              child: SizedBox(
                height: height,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: map.isEmpty
                          ? _Empty(
                              writable: state.writable,
                              onStart: () => _open(editing: true),
                            )
                          : Semantics(
                              label: l.pinboardPreview(map.nodes.length),
                              child: ExcludeSemantics(
                                child: Padding(
                                  padding: const .all(HiwiskiMetrics.space12),
                                  child: FittedBox(
                                    child: PinboardMembers(
                                      members: state.members,
                                      child: PinboardScene(
                                        key: _scene,
                                        map: map,
                                        area: area,
                                        detail: fitted,
                                        linkTarget: (target) =>
                                            state.pinboardTargets[target],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),
                    Positioned(
                      top: HiwiskiMetrics.space8,
                      right: HiwiskiMetrics.space8,
                      child: IconButton.filledTonal(
                        tooltip: l.pinboardFullscreen,
                        icon: const Icon(HiwiskiSymbols.openInFull),
                        onPressed: _open,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.writable, required this.onStart});

  final bool writable;

  /// The canvas full screen, ready for the first element. The hint named the page's
  /// "Edit", which edits its title and text and placed nothing.
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    // The card is no taller for the button: closer to its edges, and smaller where a
    // large text would not fit in it.
    return Center(
      child: Padding(
        padding: const .all(HiwiskiMetrics.space12),
        child: FittedBox(
          fit: .scaleDown,
          child: Column(
            mainAxisSize: .min,
            children: [
              Icon(
                HiwiskiSymbols.hub,
                size: HiwiskiMetrics.icon48,
                color: context.scheme.onSurfaceVariant,
              ),
              const SizedBox(height: HiwiskiMetrics.space8),
              Text(l.pinboardEmpty, textAlign: .center),
              if (writable) ...[
                const SizedBox(height: HiwiskiMetrics.space8),
                FilledButton.tonalIcon(
                  icon: const Icon(HiwiskiSymbols.add),
                  label: Text(l.pinboardEmptyStart),
                  onPressed: onStart,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
