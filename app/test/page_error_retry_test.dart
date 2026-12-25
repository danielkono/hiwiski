import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/core/ui/embedded_page.dart';
import 'package:hiwiski/core/ui/hiwiski_page.dart';
import 'package:hiwiski/core/ui/page_header.dart';
import 'package:hiwiski/core/ui/retry_scope.dart';
import 'package:material_ui/material_ui.dart';

/// **Every failed screen offers "Try again"** — the start page had none, and a
/// failure long passed stayed on it until the app was force-quit.
void main() {
  Future<void> pump(WidgetTester tester, Widget page, VoidCallback onRetry) =>
      tester.pumpWidget(
        MaterialApp(
          theme: HiwiskiTheme.light(),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          locale: const Locale('en'),
          home: RetryScope(
            onRetry: onRetry,
            // Embedded: the page without its sync banner, which needs the app.
            child: EmbeddedPage(child: page),
          ),
        ),
      );

  const header = PageHeader(title: 'Start');

  testWidgets('a screen without a retry of its own takes the app\'s', (
    tester,
  ) async {
    int asked = 0;
    await pump(
      tester,
      HiwiskiPage.error(header: header, error: StateError('locked')),
      () => asked++,
    );

    expect(
      find.text(
        'Something went wrong on this device. Try again, or '
        'restart the app.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Try again'));
    expect(asked, equals(1));
  });

  testWidgets('a screen with a retry of its own keeps it', (tester) async {
    int own = 0;
    int app = 0;
    await pump(
      tester,
      HiwiskiPage.error(
        header: header,
        error: StateError('locked'),
        onRetry: () => own++,
      ),
      () => app++,
    );

    await tester.tap(find.text('Try again'));
    expect((own, app), equals((1, 0)));
  });
}
