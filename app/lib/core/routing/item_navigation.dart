import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../components/links/view/link_preview.dart';
import '../../domain/calendar/occurrence.dart';
import '../../domain/links/link_index.dart';
import '../../domain/links/link_text.dart';
import '../../features/calendar/event/view/event_body.dart';
import '../../features/todo/detail/view/todo_body.dart';
import '../../features/todo/list/view/todo_list_body.dart';
import '../../features/wiki/pinboard/view/pinboard_camera.dart';
import '../../features/wiki/pinboard/view/pinboard_screen.dart';
import '../../features/wiki/page/view/page_preview.dart';
import '../theme/hiwiski_metrics.dart';
import '../theme/hiwiski_tokens.dart';
import '../ui/board_reading.dart';
import '../common/wire.dart';
import 'leave_for_target.dart';
import 'navigation_view_model.dart';
import 'routes.dart';

/// **A tap on a link opens its preview** — over the current page,
/// with "Open" for the full one. The preview shows the target's page as it is, without
/// its info bar.
///
/// Jumping to an item belongs here and not in the components that trigger it:
/// `core/links` knows no feature modules, and `core/routing` knows them all — it
/// assembles the screens anyway. Otherwise every screen with links would repeat the
/// same case distinction, and one of them would always be the poorer one.
///
/// [leave] closes a screen outside the app's frame first — see [LeaveForTarget],
/// which gives it otherwise.
Future<void> openLinkTarget(
  BuildContext context,
  WidgetRef ref,
  LinkItem target, {
  VoidCallback? leave,
}) {
  // On the wall tablet's board nothing opens — whatever inside it asks: it has no way
  // back from a preview nobody closes.
  if (BoardReading.within(context)) return Future.value();
  // The page's context, not the sheet's: the sheet is closed before the jump, and
  // its context goes with it.
  final page = Navigator.of(context, rootNavigator: true).context;
  // The navigator the preview goes on. On a phone that is the shell's, not the root:
  // closing only the root's popups left the preview open under the target, and "Back"
  // from there showed it again.
  final host = Navigator.of(context);
  final away = leave ?? LeaveForTarget.of(context);
  final body = ItemPreview(itemType: target.itemType, itemId: target.itemId);
  return showLinkPreview(
    context,
    target: target,
    // A link inside the preview leads out of the same screen.
    body: away == null ? body : LeaveForTarget(leave: away, child: body),
    onOpenFull: () {
      host.popUntil((route) => route is! PopupRoute);
      Navigator.of(page).popUntil((route) => route is! PopupRoute);
      away?.call();
      // Navigation: nothing to wait for and nothing that fails.
      openItem(
        page,
        ref,
        itemType: target.itemType,
        itemId: target.itemId,
        containerId: target.containerId,
        // Pushed: "Back" on the target returns to the page the link was on.
        push: true,
      ).ignore();
    },
  );
}

/// An item as a link's preview shows it — its page without the info bar. Also what a
/// pinboard's link element shows when it shows its target's content: the same view
/// of an item in both places.
class ItemPreview extends StatelessWidget {
  const ItemPreview({
    super.key,
    required this.itemType,
    required this.itemId,
    this.at,
  });

  final String itemType;
  final String itemId;

  /// An event's occurrence, where it is one of a series: its start.
  final DateTime? at;

  @override
  Widget build(BuildContext context) => switch (itemType) {
    EntityTypes.wikiPage => PagePreview(pageId: itemId),
    EntityTypes.todo => TodoBody(todoId: itemId, preview: true),
    EntityTypes.todoList => TodoListBody(listId: itemId),
    EntityTypes.event => EventBody(eventId: itemId, at: at),
    _ => const SizedBox.shrink(),
  };
}

/// A row inside a preview — a task in a list, a recipe in a collection — opens its own
/// preview on top, like a link would: going to its page would leave the preview behind.
void openPreviewOf(
  BuildContext context,
  WidgetRef ref, {
  required String itemType,
  required String itemId,
}) {
  final target = ref
      .read(navigationViewModelProvider)
      .resolve(UriReference(itemType, itemId));
  if (target != null) {
    // Navigation: nothing to wait for and nothing that fails.
    openLinkTarget(context, ref, target).ignore();
  }
}

/// Goes to an item's page. [push] puts it on top of the current page, so "Back"
/// returns here; otherwise the item's area replaces the stack.
Future<void> openItem(
  BuildContext context,
  WidgetRef ref, {
  required String itemType,
  required String itemId,
  String? containerId,
  bool push = false,
}) async {
  void show(GoRouteData route) {
    if (!push) return route.go(context);
    // The pushed route answers nothing here.
    route.push<void>(context).ignore();
  }

  final place = await locateMutation.run(
    ref,
    (tsx) => tsx
        .get(navigationViewModelProvider.notifier)
        .locate(itemType: itemType, itemId: itemId, containerId: containerId),
  );
  if (place == null || !context.mounted) return;
  switch (place) {
    case ItemPlace(itemType: EntityTypes.wikiPage):
      show(WikiRoute(pageId: itemId));
    case ItemPlace(itemType: EntityTypes.todoList):
      show(TodoListRoute(listId: itemId));
    case ItemPlace(itemType: EntityTypes.todo, :final listId?):
      show(TodoDetailRoute(listId: listId, todoId: itemId));
    case ItemPlace(itemType: EntityTypes.event):
      show(EventRoute(eventId: itemId));
  }
}

/// "Back" on a page a link can lead to: to the page it was opened from, if it was
/// pushed (see [openLinkTarget]); otherwise [toParent].
void goBack(BuildContext context, VoidCallback toParent) {
  final router = GoRouter.of(context);
  if (router.canPop()) {
    router.pop();
  } else {
    toParent();
  }
}

/// Whether "Back" has a page to return to — one below this screen: a target opened
/// from a link, a wiki page opened on the phone.
///
/// Asked of the screen's own route, not of the router: the router can pop as long as
/// anything lies on top, and the wiki's tree below an open page showed a back button
/// while the page was swiped away.
bool canGoBack(BuildContext context) =>
    ModalRoute.of(context)?.canPop ?? GoRouter.of(context).canPop();

/// Where a preview shows a pinboard, on the screen: the preview itself, and — while
/// it shows a map — the part of the map it shows ([PinboardPreviewMap]).
typedef PinboardPreviewPlace = ({Rect card, PinboardPreviewMap? map});

/// The part of the map a preview shows, in the map's units, and where on the screen
/// it is drawn there.
typedef PinboardPreviewMap = ({Rect scene, Rect drawn});

/// Opens a page's pinboard full screen, growing out of its preview, and shrinking
/// back into it when closed.
///
/// The map is the same picture all the way: it starts where the preview shows it, at
/// the preview's size, and ends where the screen shows it — the screen's frame grows
/// from the preview around it. [from] tells where the preview is and shows the map,
/// asked again in every frame: the way back ends where the preview is then, with the
/// map as it is then. `null`: the preview is gone, and the screen only fades.
///
/// A route of its own over everything, not the shell's: the canvas takes the whole
/// screen. The screen is laid out at its full size from the first frame and only shown
/// through the growing frame, so the canvas fits the map once, to the screen.
Future<void> openPinboard(
  BuildContext context, {
  required String pageId,
  required PinboardPreviewPlace? Function() from,
  bool editing = false,
}) {
  final opening = PinboardOpening();
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 360),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, _, _) =>
          PinboardScreen(pageId: pageId, opening: opening, editing: editing),
      transitionsBuilder: (context, animation, _, child) => _GrowFrom(
        from: from,
        opening: opening,
        animation: animation,
        child: child,
      ),
    ),
  );
}

/// The screen seen through a frame that grows from the preview to the whole screen,
/// the map on it carried from where the preview shows it to where the screen does.
///
/// Built the same way at every step, the way's end included, where it changes
/// nothing: a screen moved to another place in the tree at the way's end — and back
/// at the start of the way back — was built anew there as a whole, and the map
/// stalled in that frame.
class _GrowFrom extends StatefulWidget {
  const _GrowFrom({
    required this.from,
    required this.opening,
    required this.animation,
    required this.child,
  });

  final PinboardPreviewPlace? Function() from;
  final PinboardOpening opening;
  final Animation<double> animation;
  final Widget child;

  @override
  State<_GrowFrom> createState() => _GrowFromState();
}

class _GrowFromState extends State<_GrowFrom> {
  late final _curve = CurvedAnimation(
    parent: widget.animation,
    curve: Curves.easeInOutCubic,
    reverseCurve: Curves.easeInOutCubic.flipped,
  );

  /// How far the route had come when the screen first showed its map: the way out
  /// of the preview starts there and takes what time is left. Grown before, the
  /// screen showed its loading state in the frame, and the map appeared in it half
  /// way, at its full place.
  double? _start;

  @override
  void dispose() {
    _curve.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _curve,
    child: widget.child,
    builder: (context, child) {
      final screen = Offset.zero & MediaQuery.sizeOf(context);
      final t = _curve.value;
      final step = t >= 1 ? null : _step(screen, t);
      final frame = step?.frame ?? screen;
      final progress = step?.progress ?? 1;
      final scheme = context.scheme;
      return Offstage(
        // Until the screen shows its map, the preview stays in sight below.
        offstage: step == null && t < 1,
        child: Opacity(
          opacity: step?.opacity ?? 1,
          child: ClipRRect(
            clipper: _FrameClip(
              frame,
              HiwiskiMetrics.radiusCard * (1 - progress),
            ),
            clipBehavior: step == null ? .none : .antiAlias,
            // The frame's own ground, from the preview's colour to the screen's:
            // the screen, shrunk with the map, covers only part of the frame on
            // the way, and the page showed through beside it.
            child: ColoredBox(
              color:
                  Color.lerp(
                    scheme.surfaceContainerLow,
                    scheme.surface,
                    progress,
                  ) ??
                  scheme.surface,
              child: Transform(
                transform: step?.transform ?? Matrix4.identity(),
                child: child,
              ),
            ),
          ),
        ),
      );
    },
  );

  /// Where the way stands at [t]: the frame, where the screen is drawn in it and how
  /// much of it is seen. `null` while the screen does not show its map yet.
  _Step? _step(Rect screen, double t) {
    final place = widget.from();
    if (place == null) {
      // The preview is gone — left by a link: no place to come from or go back to.
      return (
        progress: t,
        frame: screen,
        transform: Matrix4.identity(),
        opacity: t,
      );
    }
    final map = place.map;
    final shown = map == null ? null : widget.opening.shown(map.scene);
    if (map == null || shown == null) {
      if (map != null && _curve.status != .reverse) return null;
      // No map in the preview: the screen as large as the frame, as a picture fills
      // its card.
      final frame = Rect.lerp(place.card, screen, t) ?? screen;
      final cover = _cover(screen.size, frame);
      return (
        progress: t,
        frame: frame,
        transform: cover,
        opacity: (t / _blend).clamp(0.0, 1.0),
      );
    }
    final progress = switch (_curve.status) {
      // Back the whole way, from where the map is seen now.
      .reverse => t,
      _ => () {
        final start = _start ??= t;
        return start >= 1 ? 1.0 : ((t - start) / (1 - start)).clamp(0.0, 1.0);
      }(),
    };
    final frame = Rect.lerp(place.card, screen, progress) ?? screen;
    final drawn = Rect.lerp(map.drawn, shown, progress) ?? shown;
    // Where the map lies on the preview's at the ends of the way, the two fade
    // into each other: the preview's edge and buttons go, and on the way back what
    // the screen had out of view comes into the preview.
    final opacity = (progress / _blend).clamp(0.0, 1.0);
    final scale = drawn.width / shown.width;
    final offset = drawn.topLeft - shown.topLeft * scale;
    return (
      progress: progress,
      frame: frame,
      transform: Matrix4.identity()
        ..translateByDouble(offset.dx, offset.dy, 0, 1)
        ..scaleByDouble(scale, scale, 1, 1),
      opacity: opacity,
    );
  }

  /// How much of the way the screen and the preview fade into each other.
  static const _blend = 0.06;

  /// The screen scaled to cover [frame], centred in it.
  static Matrix4 _cover(Size screen, Rect frame) {
    final scale = math.max(
      frame.width / screen.width,
      frame.height / screen.height,
    );
    final offset = frame.center - screen.center(Offset.zero) * scale;
    return Matrix4.identity()
      ..translateByDouble(offset.dx, offset.dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }
}

typedef _Step = ({
  double progress,
  Rect frame,
  Matrix4 transform,
  double opacity,
});

/// The growing frame, with its corners rounded as the preview's are at its start.
class _FrameClip extends CustomClipper<RRect> {
  const _FrameClip(this.frame, this.radius);

  final Rect frame;
  final double radius;

  @override
  RRect getClip(Size size) => .fromRectAndRadius(frame, .circular(radius));

  @override
  bool shouldReclip(_FrameClip oldClipper) =>
      oldClipper.frame != frame || oldClipper.radius != radius;
}

/// The jump into the view of an occurrence.
void openOccurrence(BuildContext context, Occurrence occurrence) {
  // On the wall tablet's board nothing opens: it has no way back from the event.
  if (BoardReading.within(context)) return;
  EventRoute(
    eventId: occurrence.event.id,
    at: occurrence.start.toIso8601String(),
  ).go(context);
}
