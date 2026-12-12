import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/routing/board_pinboard.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/shell/breakpoints.dart';
import '../../../../core/theme/hiwiski_metrics.dart';
import '../../../../core/theme/hiwiski_symbols.dart';
import '../../../../core/theme/hiwiski_tokens.dart';
import '../../../../core/ui/page_header.dart';
import '../../../../core/ui/hiwiski_page.dart';
import '../../view/start_tile_frame.dart';
import '../../view/start_tiles.dart';
import '../start_view_model.dart';

/// The start page: the greeting, and what the member chose to see — their tiles, or a
/// pinboard.
///
/// **Only the header and the content.** Setting it up is under *Account › Customise ›
/// Start page*: no button here takes the room of what it shows, and a pinboard, which
/// does not scroll, had no bar to pull out.
class StartScreen extends ConsumerWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = Localizations.localeOf(context).toString();
    final date = DateFormat.yMMMMEEEEd(locale).format(clock.now());
    final header = PageHeader(title: '', kicker: date);
    return ref
        .watch(startViewModelProvider)
        .when(
          skipLoadingOnReload: true,
          loading: () => HiwiskiPage.loading(header: header),
          error: (error, _) => HiwiskiPage.error(header: header, error: error),
          data: (state) {
            final l = L.of(context);
            final padding = Breakpoint.of(context).pagePadding;
            final pinboard = state.board.pinboardId;
            return HiwiskiPage(
              header: PageHeader(title: _greeting(l, state.name), kicker: date),
              // A pinboard runs under the greeting and shows more of itself; tiles
              // stay below it.
              bodyUnderHeader: pinboard != null,
              body: switch ((pinboard, state.widgets)) {
                // Opened on the part chosen for it, or with the whole map in
                // view; moved around from there.
                (final pinboard?, _) => BoardPinboard(
                  key: ValueKey(pinboard),
                  pageId: pinboard,
                  area: state.board.pinboardArea,
                ),
                (null, []) => ListView(
                  padding: padding,
                  children: const [_Empty()],
                ),
                (null, final widgets) => SingleChildScrollView(
                  padding: padding.add(
                    const .only(bottom: HiwiskiMetrics.space32),
                  ),
                  child: StartTiles(widgets: widgets),
                ),
              },
            );
          },
        );
  }

  /// "Good morning, Anna" — depending on the time of day.
  static String _greeting(L l, String name) {
    final hour = clock.now().hour;
    if (hour < 11) return l.homeGreetingMorning(name);
    if (hour < 18) return l.homeGreetingDay(name);
    return l.homeGreetingEvening(name);
  }
}

/// **Empty:** a card with the sentence and the way to set it up — never just a grey
/// sentence.
class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return StartTileFrame(
      editing: false,
      child: Column(
        crossAxisAlignment: .start,
        children: [
          Icon(HiwiskiSymbols.dashboard, color: context.scheme.primary),
          const SizedBox(height: HiwiskiMetrics.space10),
          Text(l.boardEmpty, style: context.texts.bodyLarge),
          const SizedBox(height: HiwiskiMetrics.space14),
          OutlinedButton.icon(
            icon: const Icon(HiwiskiSymbols.tune, size: HiwiskiMetrics.icon18),
            label: Text(l.startSetUp),
            onPressed: () => const StartSetupRoute().go(context),
          ),
        ],
      ),
    );
  }
}
