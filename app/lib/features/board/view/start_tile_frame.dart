import 'package:material_ui/material_ui.dart';

import '../../../core/theme/hiwiski_metrics.dart';
import '../../../core/theme/hiwiski_tokens.dart';
import '../../../core/ui/dashed_border.dart';

/// The frame of a tile: `sf1`, radius 20, line `outlv` — while it is set up
/// **dashed** in `outl`.
class StartTileFrame extends StatelessWidget {
  const StartTileFrame({
    super.key,
    required this.editing,
    required this.child,
    this.onTap,
  });

  final bool editing;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme;
    const radius = BorderRadius.all(.circular(HiwiskiMetrics.radiusWidget));
    final body = Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: editing
            ? BorderSide.none
            : BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: .antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const .all(HiwiskiMetrics.space16),
          child: child,
        ),
      ),
    );
    return editing ? DashedBorder(color: scheme.outline, child: body) : body;
  }
}
