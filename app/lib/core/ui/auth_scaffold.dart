import 'package:material_ui/material_ui.dart';

import '../theme/hiwiski_metrics.dart';
import '../theme/hiwiski_symbols.dart';
import '../theme/hiwiski_tokens.dart';
import 'loading_strip.dart';

/// The scaffold of the screens before sign-in.
///
/// A centered column with a max width of 400 — full width on a phone, the same
/// arrangement on desktop. Signing in is the same process however wide the screen is;
/// so it gets no second shape.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.children,
    this.loading = false,
    this.notice,
    this.onBack,
    this.title,
  });

  final List<Widget> children;
  final bool loading;

  /// A line **above** the content, not instead of the content.
  final Widget? notice;

  /// The arrow at the top — and Android's back: these screens are gone to, not
  /// pushed, and with nothing to go back to the system's back closed the app where
  /// the arrow led on.
  final VoidCallback? onBack;
  final String? title;

  /// Android's back as the arrow, while nothing — a dialog — lies over the screen.
  bool _back(BuildContext context) {
    final back = onBack;
    if (back == null || !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return false;
    }
    back();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            LoadingStrip(loading: loading),
            if (onBack != null || title != null)
              Padding(
                padding: const .only(
                  left: HiwiskiMetrics.space8,
                  top: HiwiskiMetrics.space4,
                  right: HiwiskiMetrics.space16,
                ),
                child: Row(
                  children: [
                    if (onBack != null)
                      IconButton(
                        icon: const Icon(HiwiskiSymbols.arrowBack),
                        onPressed: onBack,
                        tooltip: MaterialLocalizations.of(context)
                            .backButtonTooltip,
                      ),
                    if (title case final title?)
                      Expanded(
                        child: Text(title, style: context.texts.titleMedium),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                padding: const .fromLTRB(
                  HiwiskiMetrics.space24,
                  HiwiskiMetrics.space24,
                  HiwiskiMetrics.space24,
                  HiwiskiMetrics.space32,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: HiwiskiMetrics.authMaxWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: .stretch,
                      children: [
                        if (notice case final notice?) ...[
                          notice,
                          const SizedBox(height: HiwiskiMetrics.space20),
                        ],
                        ...children,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    // Only under a router that hands the system's back on — the app's always does.
    if (onBack == null ||
        Router.maybeOf(context)?.backButtonDispatcher == null) {
      return scaffold;
    }
    return BackButtonListener(
      onBackButtonPressed: () async => _back(context),
      child: scaffold,
    );
  }
}
