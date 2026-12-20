import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/costing.dart';
import '../../core/units.dart';
import '../theme.dart';
import 'common.dart';

/// Search sheet to choose an ingredient or a sub-recipe.
/// Recipes that would create a loop are left out.
Future<RecipeItem?> pickItem(BuildContext context, CostEngine e, {int? forRecipeId, bool allowRecipes = true}) {
  return showModalBottomSheet<RecipeItem>(
    context: context,
    isScrollControlled: true,
    builder: (c) => _Picker(e: e, forRecipeId: forRecipeId, allowRecipes: allowRecipes),
  );
}

class _Picker extends StatefulWidget {
  final CostEngine e;
  final int? forRecipeId;
  final bool allowRecipes;
  const _Picker({required this.e, this.forRecipeId, required this.allowRecipes});
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final ql = q.toLowerCase();
    final ings = widget.e.ingredients.values.where((i) => i.name.toLowerCase().contains(ql)).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final recs = widget.allowRecipes
        ? (widget.e.recipes.values
              .where((r) => r.name.toLowerCase().contains(ql))
              .where((r) => !widget.e.wouldCreateCycle(widget.forRecipeId, r.id!))
              .toList()
            ..sort((a, b) {
              if (a.isSubRecipe != b.isSubRecipe) return a.isSubRecipe ? -1 : 1;
              return a.name.toLowerCase().compareTo(b.name.toLowerCase());
            }))
        : <Recipe>[];
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.82,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => q = v),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search ingredient or sub-recipe'),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                if (ings.isEmpty && recs.isEmpty)
                  const EmptyState(icon: Icons.search_off, text: 'Nothing found. Add the ingredient first.'),
                if (ings.isNotEmpty) _head('Ingredients'),
                for (final i in ings)
                  ListTile(
                    leading: ItemThumb(i.imagePath, size: 40, fallback: Icons.shopping_basket_outlined),
                    title: Text(i.name),
                    subtitle: Text(_costText(i)),
                    onTap: () => Navigator.pop(context, RecipeItem(type: 'ingredient', refId: i.id!, qty: Decimal.one, unit: i.baseUnit)),
                  ),
                if (recs.isNotEmpty) _head('Recipes / sub-recipes'),
                for (final r in recs)
                  ListTile(
                    leading: ItemThumb(r.imagePath, size: 40, fallback: Icons.receipt_long_outlined),
                    title: Text(r.name),
                    subtitle: Text('Makes ${r.outputQty} ${Units.short(r.outputUnit)}${r.isSubRecipe ? ' • sub-recipe' : ''}'),
                    onTap: () => Navigator.pop(
                      context,
                      RecipeItem(type: 'recipe', refId: r.id!, qty: Decimal.one, unit: CostEngine.outputBaseUnitOf(r)),
                    ),
                  ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _head(String s) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
    child: Text(
      s,
      style: const TextStyle(color: ZColors.orange, fontWeight: FontWeight.w800),
    ),
  );

  String _costText(Ingredient i) {
    final c = CostEngine.ingredientCostOf(i);
    if (!c.ok) return c.error ?? '';
    return 'Rs. ${c.costPerBase!.round(scale: 4)} / ${Units.short(i.baseUnit)}';
  }
}
