import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/domain/wiki/wiki_models.dart';
import 'package:hiwiski/features/wiki/view/ingredient_editor.dart';
import 'package:material_ui/material_ui.dart';

/// **An ingredient's fields say what they hold.** Three bare boxes in a row left
/// open which was the amount, the unit and the product — to a screen reader as well.
void main() {
  // Filled and empty: a hidden label is not read out, and a hint beside the name
  // read it twice.
  for (final (name, ingredient) in [
    ('filled', const Ingredient(label: 'Flour', amount: 500, unit: 'g')),
    ('empty', const Ingredient(label: '')),
  ]) {
    testWidgets('amount, unit and product are named — $name', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: HiwiskiTheme.light(),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: IngredientEditor(
              ingredient: ingredient,
              onChanged: (_) {},
              onRemove: () {},
            ),
          ),
        ),
      );

      for (final name in ['Amount', 'Unit', 'Ingredient']) {
        expect(find.bySemanticsLabel(name), findsOneWidget, reason: name);
      }
      handle.dispose();
    });
  }
}
