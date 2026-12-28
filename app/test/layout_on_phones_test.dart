import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/core/ui/page_header.dart';
import 'package:hiwiski/domain/wiki/wiki_models.dart';
import 'package:hiwiski/features/wiki/area/view/wiki_area_screen.dart';
import 'package:hiwiski/features/wiki/view/ingredient_editor.dart';
import 'package:hiwiski/features/wiki/view/wiki_keys.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **On a phone, words stay whole and fields show what is in them.** In the family's
/// test the new page's kinds broke into letters, a title beside "Cancel" and "Save"
/// broke mid-word, and an ingredient's unit showed only its end.
void main() {
  const phone = Size(390, 844);

  Widget app(Widget home, {Locale locale = const Locale('de')}) => MaterialApp(
    theme: HiwiskiTheme.light(),
    localizationsDelegates: L.localizationsDelegates,
    supportedLocales: L.supportedLocales,
    locale: locale,
    home: home,
  );

  void onPhone(WidgetTester tester) {
    tester.view.physicalSize = phone;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('the kinds of a new page keep their words whole', (tester) async {
    onPhone(tester);
    SharedPreferences.setMockInitialValues({});
    final settings = await LocalSettings.open();
    final db = HiwiskiDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        databaseProvider.overrideWithValue(db),
        localSettingsProvider.overrideWithValue(settings),
        deviceTimeZoneProvider.overrideWithValue('Europe/Berlin'),
        sessionAt(signedInAnna),
      ],
    );
    addTearDown(container.dispose);
    await tester.runAsync(
      () => container.read(wikiRepositoryProvider).createPage(title: 'Haus'),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: app(const WikiAreaScreen()),
      ),
    );
    final button = find.byKey(WikiKeys.newPage);
    for (int i = 0; i < 100 && button.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    await tester.tap(button);
    await tester.pumpAndSettle();

    final l = lookupL(const Locale('de'));
    for (final label in [l.wikiKindPage, l.wikiNewRecipeFolder]) {
      final text = find.descendant(
        of: find.byKey(WikiKeys.newPageKind),
        matching: find.text(label),
      );
      expect(text, findsOneWidget, reason: label);
      final paragraph = tester.renderObject<RenderParagraph>(text);
      expect(
        paragraph.getMaxIntrinsicWidth(double.infinity),
        lessThanOrEqualTo(paragraph.size.width + 0.5),
        reason: '"$label" is cut or broken',
      );
    }

    // Nothing to create without a title.
    final create = find.widgetWithText(FilledButton, l.actionCreate);
    expect(tester.widget<FilledButton>(create).onPressed, isNull);
    await tester.enterText(find.byKey(WikiKeys.newPageTitle), 'Witze');
    await tester.pump();
    expect(tester.widget<FilledButton>(create).onPressed, isNotNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  // The test's font draws every letter as a square of its size: what fits is
  // compared, not where a real font would break.
  testWidgets(
    'a title beside "Cancel" and "Save" steps down to keep its words',
    (tester) async {
      onPhone(tester);
      Future<double?> sizeOf(String title) async {
        await tester.pumpWidget(
          app(
            Scaffold(
              body: PageHeader(
                title: title,
                onBack: () {},
                web: false,
                trailing: [
                  TextButton(onPressed: () {}, child: const Text('Cancel')),
                  FilledButton(onPressed: () {}, child: const Text('Save')),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        return tester.widget<Text>(find.text(title)).style?.fontSize;
      }

      final headline = HiwiskiTheme.light().textTheme.headlineMedium?.fontSize;

      expect(await sizeOf('Plan'), equals(headline));
      expect(await sizeOf('Silvester'), lessThan(headline!));
    },
  );

  // Four of the test font's square letters: in a number field's width the start of
  // the unit scrolled out of sight — "Kugeln" showed as "geln".
  testWidgets('an ingredient\'s unit shows whole', (tester) async {
    onPhone(tester);
    await tester.pumpWidget(
      app(
        Scaffold(
          body: IngredientEditor(
            ingredient: const Ingredient(
              label: 'Mozzarella',
              amount: 2,
              unit: 'Dose',
            ),
            onChanged: (_) {},
            onRemove: () {},
          ),
        ),
      ),
    );

    final field = find.byWidgetPredicate(
      (widget) => widget is EditableText && widget.controller.text == 'Dose',
    );
    final unit = tester.state<EditableTextState>(field).renderEditable;
    expect(
      unit.getMaxIntrinsicWidth(double.infinity),
      lessThanOrEqualTo(unit.size.width + 0.5),
    );
  });
}
