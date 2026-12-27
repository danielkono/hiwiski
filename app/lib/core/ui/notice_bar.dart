import 'package:material_ui/material_ui.dart';

import '../api/hiwiski_failure.dart';
import '../l10n/generated/app_localizations.dart';
import '../theme/hiwiski_metrics.dart';
import '../theme/hiwiski_symbols.dart';
import '../theme/hiwiski_tokens.dart';
import 'app_log_scope.dart';
import 'failure_text.dart';

/// A line **above** the content, not instead of the content.
///
/// That applies to errors, to the offline notice and to the conflict banner: the
/// content stays visible and usable.
class NoticeBar extends StatelessWidget {
  const NoticeBar({
    super.key,
    required this.icon,
    required this.text,
    this.background,
    this.foreground,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
    this.onDetails,
  });

  /// **offline** — everything usable, one line in the content.
  factory NoticeBar.offline(
    BuildContext context, {
    String? text,
    VoidCallback? onDismiss,
  }) => .new(
    icon: HiwiskiSymbols.cloudOff,
    text: text ?? L.of(context).stateOffline,
    onDismiss: onDismiss,
  );

  /// **error** — line above the content.
  factory NoticeBar.error(
    BuildContext context, {
    required String text,
    VoidCallback? onRetry,
    VoidCallback? onDetails,
  }) => .new(
    icon: HiwiskiSymbols.errorOutline,
    text: text,
    background: Theme.of(context).colorScheme.errorContainer,
    foreground: Theme.of(context).colorScheme.onErrorContainer,
    actionLabel: onRetry == null ? null : L.of(context).actionRetry,
    onAction: onRetry,
    onDetails: onDetails,
  );

  /// **error** of whatever failed — a ViewModel's state, a call: its sentence
  /// (`failure_text.dart`), an error that is not the server's as one of the device.
  /// That one leads to the app log ([AppLogScope]): to its entry where the log
  /// recorded it, to the log's page otherwise.
  factory NoticeBar.failure(
    BuildContext context, {
    required Object error,
    VoidCallback? onRetry,
  }) {
    final failure = HiwiskiFailure.from(error);
    final open = failure.code == FailureCodes.deviceError
        ? AppLogScope.maybeOf(context)
        : null;
    return .error(
      context,
      text: failureText(context, failure),
      onRetry: onRetry,
      onDetails: open == null ? null : () => open(failure.correlationId),
    );
  }

  /// **read-only** — visible notice **with a reason**.
  factory NoticeBar.readOnly(BuildContext context, {required String reason}) =>
      .new(icon: HiwiskiSymbols.lock, text: reason);

  final IconData icon;
  final String text;
  final Color? background;
  final Color? foreground;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Closes the notice — with a cross at its end, for one the member may put away.
  final VoidCallback? onDismiss;

  /// "Details", before the action: where more is to be found about it.
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme;
    final bg = background ?? scheme.surfaceContainer;
    final fg = foreground ?? scheme.onSurfaceVariant;

    return Container(
      width: .infinity,
      padding: const .symmetric(
        horizontal: HiwiskiMetrics.space16,
        vertical: HiwiskiMetrics.space10,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const .all(.circular(HiwiskiMetrics.radiusChip)),
      ),
      child: Row(
        children: [
          Icon(icon, size: HiwiskiMetrics.icon20, color: fg),
          const SizedBox(width: HiwiskiMetrics.space10),
          Expanded(
            child: Text(
              text,
              style: context.texts.bodySmall?.copyWith(color: fg),
            ),
          ),
          if (onDetails case final details?)
            TextButton(
              onPressed: details,
              child: Text(L.of(context).actionDetails),
            ),
          if ((actionLabel, onAction) case (final label?, final action?))
            TextButton(onPressed: action, child: Text(label)),
          if (onDismiss case final dismiss?)
            IconButton(
              onPressed: dismiss,
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              visualDensity: .compact,
              icon: Icon(
                HiwiskiSymbols.close,
                size: HiwiskiMetrics.icon18,
                color: fg,
              ),
            ),
        ],
      ),
    );
  }
}
