import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../domain/wiki/page_moves.dart';
import 'wiki_keys.dart';

/// Whether to move [page] although it shows it to [viewers] — asked before the move,
/// from the page and from the tree alike. A private diary moved under the family's
/// page was shown to the family without a word.
Future<bool> confirmMoveShows(
  BuildContext context, {
  required String page,
  required NewViewers viewers,
}) async {
  final l = L.of(context);
  final move = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.wikiMoveShowsTitle(page)),
      content: Text(switch (viewers.names) {
        final names? => l.wikiMoveShowsBody(viewers.under, names.join(', ')),
        null => l.wikiMoveShowsBodyUnknown(viewers.under),
      }),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l.actionCancel),
        ),
        FilledButton(
          key: WikiKeys.moveShowsConfirm,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l.wikiMoveShowsConfirm),
        ),
      ],
    ),
  );
  return move ?? false;
}
