import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/hiwiski_symbols.dart';

/// The button in an image's corner that opens it large — the same on a text's
/// images and on a recipe's.
class OpenLargeButton extends StatelessWidget {
  const OpenLargeButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: L.of(context).wikiImageOpen,
    icon: const Icon(HiwiskiSymbols.openInFull),
    onPressed: onPressed,
  );
}
