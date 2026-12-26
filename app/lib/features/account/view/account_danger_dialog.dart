import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/hiwiski_tokens.dart';

/// Asks before something on this device is deleted for good — the confirming button
/// in the colour of an error.
class AccountDangerDialog extends StatelessWidget {
  const AccountDangerDialog({
    super.key,
    required this.title,
    required this.body,
    required this.action,
    required this.confirmKey,
  });

  final String title;
  final String body;
  final String action;
  final Key confirmKey;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final scheme = context.scheme;
    return AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l.actionCancel),
        ),
        FilledButton(
          key: confirmKey,
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(action),
        ),
      ],
    );
  }
}
