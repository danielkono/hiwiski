import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/shell/breakpoints.dart';
import '../../../../core/theme/hiwiski_metrics.dart';
import '../../../../core/theme/hiwiski_symbols.dart';
import '../../../../core/theme/hiwiski_tokens.dart';
import '../../../../core/ui/page_header.dart';
import '../../../../core/ui/hiwiski_page.dart';
import '../../../../domain/board/widget_kinds.dart';
import '../../view/board_pinboard_field.dart';
import '../../view/start_greeting.dart';
import '../../view/start_tiles.dart';
import '../start_setup_view_model.dart';
import '../../../../core/ui/widget_kind_label.dart';

/// Setting up the start page — under *Customise*, so that the start page itself shows
/// only what it is for: a pinboard instead of the tiles, or the tiles, added,
/// configured and taken away here.
class StartSetupScreen extends ConsumerWidget {
  const StartSetupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final header = PageHeader(
      title: l.startSetupTitle,
      onBack: () => const CustomizeRoute().go(context),
    );
    return ref
        .watch(startSetupViewModelProvider)
        .when(
          skipLoadingOnReload: true,
          loading: () => HiwiskiPage.loading(header: header),
          error: (error, _) => HiwiskiPage.error(header: header, error: error),
          data: (state) {
            final padding = Breakpoint.of(context).pagePadding;
            final muted = context.scheme.onSurfaceVariant;
            final tiles = state.board.pinboardId == null;
            return HiwiskiPage(
              header: header,
              body: ListView(
                padding: padding.add(
                  const .only(bottom: HiwiskiMetrics.space32),
                ),
                children: [
                  Text(
                    l.startSetupHint,
                    style: context.texts.bodyMedium?.copyWith(color: muted),
                  ),
                  const SizedBox(height: HiwiskiMetrics.space16),
                  BoardPinboardField(
                    pinboards: state.pinboards,
                    selected: state.board.pinboardId,
                    onSelected: (pageId) => ref
                        .read(startSetupViewModelProvider.notifier)
                        .setPinboard(pageId),
                    area: state.board.pinboardArea,
                    onArea: (area) => ref
                        .read(startSetupViewModelProvider.notifier)
                        .setPinboardArea(area),
                    // Chosen under the greeting, as the start page shows it.
                    over: startHeaderOf(context, state.name),
                  ),
                  // A pinboard shown instead: the tiles stay on the board, out of
                  // sight here as on the start page, until the choice goes back.
                  if (tiles) ...[
                    const Divider(height: HiwiskiMetrics.space32),
                    Text(
                      l.startSetupWidgets,
                      style: context.tokens.text.sectionLabel,
                    ),
                    const SizedBox(height: HiwiskiMetrics.space4),
                    Text(
                      l.boardEditHint,
                      style: context.texts.bodySmall?.copyWith(color: muted),
                    ),
                    const SizedBox(height: HiwiskiMetrics.space12),
                    Wrap(
                      spacing: HiwiskiMetrics.space8,
                      runSpacing: HiwiskiMetrics.space8,
                      children: [
                        for (final kind in WidgetKind.forStartBoard)
                          OutlinedButton.icon(
                            icon: const Icon(
                              HiwiskiSymbols.add,
                              size: HiwiskiMetrics.icon18,
                            ),
                            label: Text(widgetKindLabel(l, kind)),
                            onPressed: () => ref
                                .read(startSetupViewModelProvider.notifier)
                                .addWidget(kind),
                          ),
                      ],
                    ),
                    const SizedBox(height: HiwiskiMetrics.space16),
                    StartTiles(
                      widgets: state.widgets,
                      onDelete: (widget) => ref
                          .read(startSetupViewModelProvider.notifier)
                          .deleteWidget(widget),
                    ),
                  ],
                ],
              ),
            );
          },
        );
  }
}
