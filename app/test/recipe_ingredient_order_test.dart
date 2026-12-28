import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/domain/wiki/wiki_models.dart';
import 'package:hiwiski/domain/wiki/wiki_page.dart';
import 'package:hiwiski/features/wiki/page/page_view_model.dart';
import 'package:hiwiski/features/wiki/page/view/recipe/recipe_kind.dart';
import 'package:hiwiski/features/wiki/view/wiki_keys.dart';

/// **While a recipe is edited its ingredients move by drag and drop**, by the grip
/// at the start of each row — and a row keeps what was typed in it.
void main() {
  final pancakes = WikiPage(
    id: 'r1',
    ownerId: 'anna',
    version: 1,
    position: 0,
    kind: PageKinds.recipe,
    title: 'Pancakes',
    content: '',
    properties: jsonEncode({
      'ingredients': [
        for (final label in ['Flour', 'Milk', 'Eggs'])
          Ingredient(label: label).toJson(),
      ],
    }),
    tags: '',
  );

  Future<RecipeDraft> edit(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final draft = RecipeDraft(pancakes);
    addTearDown(draft.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: HiwiskiTheme.light(),
        localizationsDelegates: L.localizationsDelegates,
        supportedLocales: L.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: ListenableBuilder(
            listenable: draft,
            builder: (context, _) => ListView(children: draft.fields(context)),
          ),
        ),
      ),
    );
    return draft;
  }

  testWidgets('a row dragged by its grip takes another place', (tester) async {
    await edit(tester);
    double top(String label) => tester.getTopLeft(find.text(label)).dy;
    expect(top('Flour'), lessThan(top('Milk')));

    final rowHeight = top('Milk') - top('Flour');
    final grip = await tester.startGesture(
      tester.getCenter(find.byKey(WikiKeys.recipeIngredientHandle(0))),
    );
    await tester.pump(const Duration(milliseconds: 50));
    for (int i = 0; i < 10; i++) {
      await grip.moveBy(Offset(0, rowHeight * 0.25));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await grip.up();
    await tester.pumpAndSettle();

    expect(top('Milk'), lessThan(top('Eggs')));
    expect(top('Eggs'), lessThan(top('Flour')));
  });

  // Saved without its name, a row with "800" was gone without a word, and three bare
  // boxes did not say which was the name.
  testWidgets('a row with only its amount or unit is kept, an empty one not', (
    tester,
  ) async {
    final draft = await edit(tester);
    for (int i = 0; i < 3; i++) {
      await tester.tap(find.text('Add ingredient'));
      await tester.pump();
    }
    await tester.enterText(
      find.widgetWithText(TextField, 'Amount').at(3),
      '800',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Unit').at(4), 'ml');
    expect(find.text('Ingredient'), findsWidgets, reason: 'the empty names');

    final saved = _Saved();
    await draft.save(saved, pancakes, title: null, content: null);

    final ingredients = saved.properties[WireFields.ingredients]! as List;
    expect(ingredients, hasLength(5), reason: 'the empty row is left out');
    expect(
      Ingredient.fromJson(ingredients[3] as Map<String, dynamic>).amount,
      equals(800),
    );
    expect(
      Ingredient.fromJson(ingredients[4] as Map<String, dynamic>).unit,
      equals('ml'),
    );
  });

  test('without a name there is nothing to buy', () {
    expect(const Ingredient(label: '', amount: 800).named, isFalse);
    expect(const Ingredient(label: '', amount: 800).blank, isFalse);
    expect(const Ingredient(label: ' ').blank, isTrue);
  });
}

class _Saved extends PageViewModel {
  Map<String, Object?> properties = const {};

  @override
  Future<void> edit(
    WikiPage page, {
    String? title,
    String? content,
    Map<String, Object?> properties = const {},
  }) async => this.properties = properties;
}
