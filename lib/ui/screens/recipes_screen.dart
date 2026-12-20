import 'package:material_ui/material_ui.dart';

import '../../core/costing.dart';
import '../../core/money.dart';
import '../../core/units.dart';
import '../../data/repo.dart';
import '../../l10n/strings.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/loader.dart';
import 'recipe_compare_screen.dart';
import 'recipe_editor_screen.dart';

class RecipesScreen extends StatefulWidget {
  const RecipesScreen({super.key});
  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  String q = '';
  int? cat;
  bool subOnly = false;
  bool compareMode = false;
  final Set<int> picked = {};

  @override
  Widget build(BuildContext context) {
    return Loader<(CostEngine, List<Category>)>(
      load: (s) async => (await s.repo.engine(s.bid), await s.repo.categories(s.bid, 'recipe')),
      builder: (context, d) {
        final (e, cats) = d;
        final catName = {for (final c in cats) c.id: c.name};
        final ql = q.toLowerCase();
        final list =
            e.recipes.values
                .where((r) => cat == null || r.categoryId == cat)
                .where((r) => !subOnly || r.isSubRecipe)
                .where((r) => ql.isEmpty || r.name.toLowerCase().contains(ql))
                .toList()
              ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: compareMode
              ? FloatingActionButton.extended(
                  backgroundColor: ZColors.orange,
                  onPressed: picked.length < 2
                      ? null
                      : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecipeCompareScreen(ids: picked.toList()))),
                  icon: const Icon(Icons.compare_arrows, color: Colors.white),
                  label: Text('${t('Compare')} (${picked.length})', style: const TextStyle(color: Colors.white)),
                )
              : FloatingActionButton.extended(
                  backgroundColor: ZColors.orange,
                  onPressed: () => _open(context, null),
                  icon: const Icon(Icons.add, color: Colors.white),
                  label: Text(
                    t('New Recipe'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                child: PageHeader(
                  icon: Icons.receipt_long_outlined,
                  title: t('Recipe Costing'),
                  subtitle: 'Recipe cost, selling price and profit',
                  action: IconButton(
                    tooltip: t('Compare'),
                    icon: Icon(Icons.compare_arrows, color: compareMode ? ZColors.orange : null),
                    onPressed: () => setState(() {
                      compareMode = !compareMode;
                      picked.clear();
                    }),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                child: TextField(
                  onChanged: (v) => setState(() => q = v),
                  decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: t('Search recipe')),
                ),
              ),
              SizedBox(
                height: 46,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  children: [
                    _chip(
                      '${t('All')} (${e.recipes.length})',
                      cat == null && !subOnly,
                      () => setState(() {
                        cat = null;
                        subOnly = false;
                      }),
                    ),
                    _chip(t('Sub-recipe'), subOnly, () => setState(() => subOnly = !subOnly)),
                    for (final c in cats.where((c) => e.recipes.values.any((r) => r.categoryId == c.id)))
                      _chip(c.name, cat == c.id, () => setState(() => cat = cat == c.id ? null : c.id)),
                  ],
                ),
              ),
              if (compareMode)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Text('Tick 2 or more recipes to compare', style: TextStyle(color: context.dim)),
                ),
              Expanded(
                child: list.isEmpty
                    ? ListView(
                        children: [
                          EmptyState(
                            icon: Icons.receipt_long_outlined,
                            text: e.recipes.isEmpty
                                ? 'No recipes yet. Create your first recipe, for example Chicken Pizza or Pizza Sauce.'
                                : 'No recipe matches.',
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 100),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (c, k) {
                          final r = list[k];
                          final rc = e.recipeCost(r.id!);
                          return _RecipeCard(
                            r: r,
                            c: rc,
                            category: catName[r.categoryId],
                            selected: picked.contains(r.id),
                            compareMode: compareMode,
                            onTap: () {
                              if (compareMode) {
                                setState(() => picked.contains(r.id) ? picked.remove(r.id) : picked.add(r.id!));
                              } else {
                                _open(context, r.id);
                              }
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _chip(String label, bool sel, VoidCallback onTap) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 8),
    child: ChoiceChip(label: Text(label), selected: sel, onSelected: (_) => onTap()),
  );

  void _open(BuildContext context, int? id) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecipeEditorScreen(recipeId: id)));
}

class _RecipeCard extends StatelessWidget {
  final Recipe r;
  final RecipeCost c;
  final String? category;
  final bool selected;
  final bool compareMode;
  final VoidCallback onTap;
  const _RecipeCard({
    required this.r,
    required this.c,
    this.category,
    required this.selected,
    required this.compareMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final a = c.analysis;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: selected
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: ZColors.orange, width: 2),
            )
          : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              if (compareMode)
                Checkbox(value: selected, onChanged: (_) => onTap())
              else
                ItemThumb(r.imagePath, fallback: r.pizzaFlavourId != null ? Icons.local_pizza_outlined : Icons.restaurant, size: 60),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (category != null) Pill(category!),
                        if (r.isSubRecipe) const Pill('Sub-recipe', color: ZColors.purple),
                        if (r.sizeLabel.isNotEmpty) Pill(r.sizeLabel, color: ZColors.blue),
                        if (!c.complete) const Pill('Missing info', color: ZColors.amber),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      r.isSubRecipe
                          ? 'Food cost ${M.rs(c.foodCost)} for ${M.num(r.outputQty)} ${Units.short(r.outputUnit)}'
                          : 'Cost ${M.rs(c.totalDirect)}  •  Price ${M.rs(r.sellingPrice)}',
                      style: TextStyle(fontSize: 12.5, color: context.dim),
                    ),
                  ],
                ),
              ),
              if (!r.isSubRecipe)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      M.percent(a.foodCostPct),
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: pctColor(a.foodCostPct, a.targetPct)),
                    ),
                    Text('food cost', style: TextStyle(fontSize: 10.5, color: context.dim)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
