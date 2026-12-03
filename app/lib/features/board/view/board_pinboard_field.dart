import 'package:flutter/material.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/hiwiski_metrics.dart';
import '../../../core/theme/hiwiski_tokens.dart';
import '../../../domain/wiki/wiki_page.dart';
import 'board_keys.dart';

/// The pinboard a board shows instead of its tiles — chosen in the settings of the
/// start page and of the dashboard.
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
  });

  /// What can be chosen: the pinboards this member sees.
  final List<WikiPage> pinboards;

  /// The pinboard chosen now; `null`: the tiles.
  final String? selected;

  final ValueChanged<String?> onSelected;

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
        const SizedBox(height: HiwiskiMetrics.space8),
        // Keyed by the choice: chosen elsewhere — on another device — the menu shows
        // that choice, where it kept its first one otherwise.
        KeyedSubtree(
          key: ValueKey(selected),
          child: DropdownMenu<String?>(
            key: BoardKeys.pinboardField,
            initialSelection: selected,
            enabled: pinboards.isNotEmpty || selected != null,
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
    );
  }
}
