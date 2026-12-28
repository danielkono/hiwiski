import 'package:material_ui/material_ui.dart';

import '../theme/hiwiski_metrics.dart';
import '../theme/hiwiski_tokens.dart';

/// The progress bar: 4 high, background `sf3`, fill `pri`.
///
/// Only a picture: the counts stand beside it as text. As a progress bar to
/// assistive technology it also made the card around it one — a list's card was
/// announced as a progress bar, not as something that opens the list.
class ThinProgress extends StatelessWidget {
  const ThinProgress({super.key, required this.value});

  final double value;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: const .all(.circular(HiwiskiMetrics.radiusBar)),
      child: LinearProgressIndicator(
        value: value,
        minHeight: HiwiskiMetrics.barHeight,
        color: context.scheme.primary,
        backgroundColor: context.scheme.surfaceContainerHigh,
      ),
    ),
  );
}
