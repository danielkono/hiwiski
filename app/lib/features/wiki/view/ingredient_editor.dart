import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/hiwiski_metrics.dart';
import '../../../core/theme/hiwiski_symbols.dart';
import '../../../core/theme/hiwiski_tokens.dart';
import '../../../domain/wiki/wiki_models.dart';

/// An ingredient row: amount, unit, product, and a cross to remove it.
///
/// Used by the import's review screen — **uncertainly parsed ones marked and
/// correctable** — and by editing a recipe, where the ingredients are typed by hand.
class IngredientEditor extends StatelessWidget {
  const IngredientEditor({
    super.key,
    required this.ingredient,
    required this.onChanged,
    required this.onRemove,
    this.handle,
  });

  /// At the start of the row: the grip that drags it to another place, while editing
  /// a recipe.
  final Widget? handle;

  final Ingredient ingredient;
  final ValueChanged<Ingredient> onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final marked = ingredient.uncertain;

    return Container(
      margin: const .only(bottom: HiwiskiMetrics.space8),
      padding: const .all(HiwiskiMetrics.space8),
      decoration: BoxDecoration(
        borderRadius: const .all(.circular(HiwiskiMetrics.radiusChip)),
        border: .fromBorderSide(
          BorderSide(
            color: marked ? context.scheme.error : context.tokens.divider,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: .start,
        children: [
          Row(
            children: [
              ?handle,
              SizedBox(
                width: HiwiskiMetrics.shortFieldWidth,
                child: Semantics(
                  label: l.recipeIngredientAmount,
                  child: TextFormField(
                    initialValue: formatAmount(ingredient.amount),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: _named(l.recipeIngredientAmount),
                    // Built anew rather than `copyWith`: an emptied field has to clear the
                    // amount, and `copyWith` would keep the old one.
                    onChanged: (value) => onChanged(
                      _with(
                        ingredient,
                        amount: double.tryParse(value.replaceAll(',', '.')),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: HiwiskiMetrics.shortFieldWidth,
                child: Semantics(
                  label: l.recipeIngredientUnit,
                  child: TextFormField(
                    initialValue: ingredient.unit ?? '',
                    decoration: _named(l.recipeIngredientUnit),
                    onChanged: (value) => onChanged(
                      _with(
                        ingredient,
                        unit: value.trim().isEmpty ? null : value.trim(),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Semantics(
                  label: l.recipeIngredientProduct,
                  child: TextFormField(
                    initialValue: ingredient.label,
                    decoration: _named(l.recipeIngredientProduct),
                    onChanged: (value) => onChanged(
                      ingredient.copyWith(label: value, uncertain: false),
                    ),
                  ),
                ),
              ),
              IconButton(
                iconSize: HiwiskiMetrics.icon18,
                icon: const Icon(HiwiskiSymbols.close),
                tooltip: L.of(context).recipeIngredientRemove,
                onPressed: onRemove,
              ),
            ],
          ),
          if (marked)
            Padding(
              padding: const .only(top: HiwiskiMetrics.space4),
              child: Text(
                l.recipeImportUncertain,
                style: context.texts.bodySmall?.copyWith(
                  color: context.scheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A field's look, with its [name] shown while it is empty. Three bare boxes in a
/// row left open which was the amount, the unit and the product. A screen reader
/// hears the name from the `Semantics` around the field, filled or not — once, so
/// the hint is left out of it.
InputDecoration _named(String name) => .new(
  isDense: true,
  border: .none,
  hint: ExcludeSemantics(child: Text(name)),
);

/// The ingredient with a new amount or unit — `null` included. Whoever touches a row
/// has reviewed it, so it is no longer uncertain.
Ingredient _with(
  Ingredient base, {
  Object? amount = _keep,
  Object? unit = _keep,
}) => .new(
  label: base.label,
  amount: identical(amount, _keep) ? base.amount : amount as double?,
  unit: identical(unit, _keep) ? base.unit : unit as String?,
  productId: base.productId,
  staple: base.staple,
  optional: base.optional,
);

const _keep = Object();
