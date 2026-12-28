import 'package:flutter/services.dart' show MethodCall;
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/core/ui/password_field.dart';
import 'package:material_ui/material_ui.dart';

/// **A password does not stay in the browser's page once its field is gone.** The
/// browser kept every field typed into as a hidden form with its value; after the
/// setup the passwords were readable in the page until it was reloaded.
void main() {
  Future<void> show(WidgetTester tester, {required bool web}) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: HiwiskiTheme.light(),
        localizationsDelegates: L.localizationsDelegates,
        supportedLocales: L.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: PasswordField(
            controller: controller,
            label: 'Password',
            web: web,
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'secret');
    tester.testTextInput.log.clear();
    await tester.pumpWidget(const SizedBox());
  }

  Iterable<MethodCall> finished(WidgetTester tester) => tester.testTextInput.log
      .where((call) => call.method == 'TextInput.finishAutofillContext');

  testWidgets('in a browser, the field gone, its forms go without saving', (
    tester,
  ) async {
    await show(tester, web: true);

    expect(finished(tester).map((call) => call.arguments), equals([false]));
  });

  testWidgets('elsewhere nothing changes', (tester) async {
    await show(tester, web: false);

    expect(finished(tester), isEmpty);
  });
}
