import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/hiwiski_metrics.dart';
import '../../../core/theme/hiwiski_symbols.dart';
import '../../../core/theme/hiwiski_tokens.dart';
import '../../../domain/board/board_items.dart';
import '../../../domain/board/widget_kinds.dart';
import '../widget_config/view/widget_config_sheet.dart';
import 'start_tile_frame.dart';
import '../widget_tile/view/widget_summary.dart';
import '../widget_tile/view/widget_tile.dart';
import '../../../core/ui/widget_kind_label.dart';

/// The start board's tiles — on the start page, where a tap leads into the module a
/// tile shows, and in its setup, where a tap configures it and [onDelete] takes it
/// away.
///
/// **Widget grid, minimum width 320, spacing 14. The tiles have different heights —
/// this is the one place where a `GridView` is not enough.** Hence
/// `flutter_staggered_grid_view`, a deliberate dependency. It does not scroll itself:
/// the start page scrolls it, the setup lists it among its other parts.
class StartTiles extends StatelessWidget {
  const StartTiles({super.key, required this.widgets, this.onDelete});

  final List<BoardWidget> widgets;

  /// Set up: each tile configured with a tap, taken away with this.
  final ValueChanged<BoardWidget>? onDelete;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = (constraints.maxWidth / HiwiskiMetrics.gridMinWidget)
          .floor()
          .clamp(1, 6);
      // Staggered rather than masonry: a tile may span more than one column
      // (StartWidth) — the week overview needs the room.
      return StaggeredGrid.count(
        crossAxisCount: columns,
        mainAxisSpacing: HiwiskiMetrics.space14,
        crossAxisSpacing: HiwiskiMetrics.space14,
        children: [
          for (final widget in widgets)
            StaggeredGridTile.fit(
              crossAxisCellCount: StartWidth.of(
                WidgetConfig.decode(widget.config),
                WidgetKind.tryParse(widget.kind),
              ).span(columns),
              child: _Card(widget: widget, onDelete: onDelete),
            ),
        ],
      );
    },
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.widget, required this.onDelete});

  final BoardWidget widget;
  final ValueChanged<BoardWidget>? onDelete;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final kind = WidgetKind.tryParse(widget.kind);
    final title = kind == null ? widget.kind : widgetKindLabel(l, kind);
    final scheme = context.scheme;
    final onDelete = this.onDelete;
    final editing = onDelete != null;

    return StartTileFrame(
      editing: editing,
      // Tapping the card leads into the module; while it is set up it opens its
      // configuration.
      onTap: editing
          ? () =>
                showWidgetConfigSheet(context, widget: widget, startBoard: true)
          : () => openWidgetTarget(context, widget),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Row(
            children: [
              Icon(
                _icon(kind),
                size: HiwiskiMetrics.icon20,
                color: scheme.primary,
              ),
              const SizedBox(width: HiwiskiMetrics.space8),
              Expanded(
                child: Text(
                  title,
                  style: context.texts.labelLarge?.copyWith(
                    color: scheme.primary,
                    fontWeight: .w600,
                  ),
                ),
              ),
              if (editing) ...[
                IconButton.filledTonal(
                  iconSize: HiwiskiMetrics.icon20,
                  tooltip: l.boardConfigure,
                  icon: const Icon(HiwiskiSymbols.tune),
                  onPressed: () => showWidgetConfigSheet(
                    context,
                    widget: widget,
                    startBoard: true,
                  ),
                ),
                IconButton(
                  iconSize: HiwiskiMetrics.icon20,
                  color: scheme.error,
                  tooltip: l.actionDelete,
                  icon: const Icon(HiwiskiSymbols.delete),
                  onPressed: () => onDelete(widget),
                ),
              ] else
                Icon(
                  HiwiskiSymbols.chevronRight,
                  size: HiwiskiMetrics.icon20,
                  color: scheme.onSurfaceVariant,
                ),
            ],
          ),
          const SizedBox(height: HiwiskiMetrics.space10),
          WidgetTile(widget: widget, interactive: !editing),
          const SizedBox(height: HiwiskiMetrics.space10),
          WidgetSummary(widget: widget),
        ],
      ),
    );
  }

  static IconData _icon(WidgetKind? kind) => switch (kind) {
    .clock => HiwiskiSymbols.schedule,
    .calendar => HiwiskiSymbols.event,
    .calendarWeek => HiwiskiSymbols.viewWeek,
    .todoLists || .todoList => HiwiskiSymbols.checklist,
    .shoppingList => HiwiskiSymbols.shoppingCart,
    .kanbanBoard => HiwiskiSymbols.viewKanban,
    .recipe => HiwiskiSymbols.restaurant,
    .wikiPage => HiwiskiSymbols.menuBook,
    .note => HiwiskiSymbols.description,
    _ => HiwiskiSymbols.help,
  };
}
