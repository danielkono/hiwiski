import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/routing/board_pinboard.dart';
import '../../../core/theme/hiwiski_metrics.dart';
import '../../../core/theme/hiwiski_symbols.dart';
import '../../../core/theme/hiwiski_tokens.dart';
import '../../../domain/wiki/wiki_page.dart';
import 'board_keys.dart';

/// The pinboard a board shows instead of its tiles — chosen in the settings of the
/// start page and of the dashboard —, and the part of it the board opens on.
///
/// A chosen pinboard that is gone, archived or no longer shared stays chosen and says
/// so: the board shows a notice in its place until another is chosen, rather than
/// falling back to tiles nobody chose to show.
class BoardPinboardField extends StatelessWidget {
  const BoardPinboardField({
    super.key,
    required this.pinboards,
    required this.selected,
    required this.onSelected,
    this.area,
    this.onArea,
    this.over,
  });

  /// What can be chosen: the pinboards this member sees.
  final List<WikiPage> pinboards;

  /// The pinboard chosen now; `null`: the tiles.
  final String? selected;

  final ValueChanged<String?> onSelected;

  /// The part of the pinboard the board opens on; `null`: the whole pinboard.
  final Rect? area;

  /// Chooses another part — `null`: the whole pinboard again.
  final ValueChanged<Rect?>? onArea;

  /// The header the board lays over its pinboard — the start page's greeting —, the
  /// part is chosen under it as it will be seen; `null`: nothing lies over it.
  final ({String title, String kicker})? over;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final selected = this.selected;
    final missing =
        selected != null && !pinboards.any((page) => page.id == selected);
    return Column(
      crossAxisAlignment: .start,
      children: [
        Text(l.boardPinboard, style: context.tokens.text.sectionLabel),
        const SizedBox(height: HiwiskiMetrics.space4),
        Text(
          pinboards.isEmpty && selected == null
              ? l.boardPinboardNoneYet
              : l.boardPinboardHint,
          style: context.texts.bodySmall?.copyWith(
            color: context.scheme.onSurfaceVariant,
          ),
        ),
        // With nothing to choose, the note above says so, and no menu stands there:
        // one that cannot open was a disabled, empty field to a screen reader.
        if (pinboards.isNotEmpty || selected != null) ...[
          const SizedBox(height: HiwiskiMetrics.space8),
          // Keyed by the choice: chosen elsewhere — on another device — the menu shows
          // that choice, where it kept its first one otherwise.
          KeyedSubtree(
            key: ValueKey(selected),
            child: DropdownMenu<String?>(
              key: BoardKeys.pinboardField,
              initialSelection: selected,
              dropdownMenuEntries: [
                DropdownMenuEntry(value: null, label: l.boardPinboardNone),
                for (final page in pinboards)
                  DropdownMenuEntry(value: page.id, label: page.title),
                if (missing)
                  DropdownMenuEntry(
                    value: selected,
                    label: l.boardPinboardMissing,
                  ),
              ],
              onSelected: (pageId) {
                if (pageId != this.selected) onSelected(pageId);
              },
            ),
          ),
        ],
        if (onArea case final onArea? when selected != null && !missing) ...[
          const SizedBox(height: HiwiskiMetrics.space16),
          Text(l.boardPinboardArea, style: context.tokens.text.sectionLabel),
          const SizedBox(height: HiwiskiMetrics.space4),
          Text(
            area == null ? l.boardPinboardAreaWhole : l.boardPinboardAreaOwn,
            style: context.texts.bodySmall?.copyWith(
              color: context.scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: HiwiskiMetrics.space8),
          Wrap(
            spacing: HiwiskiMetrics.space8,
            runSpacing: HiwiskiMetrics.space8,
            children: [
              OutlinedButton.icon(
                key: BoardKeys.pinboardArea,
                icon: const Icon(HiwiskiSymbols.aspectRatio),
                label: Text(l.boardPinboardAreaChoose),
                onPressed: () async {
                  final chosen = await chooseBoardPinboardArea(
                    context,
                    pageId: selected,
                    area: area,
                    over: over,
                  );
                  if (chosen != null) onArea(chosen);
                },
              ),
              if (area != null)
                TextButton(
                  key: BoardKeys.pinboardAreaReset,
                  onPressed: () => onArea(null),
                  child: Text(l.boardPinboardAreaReset),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
