import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/costing.dart';
import '../../core/money.dart';
import '../../data/repo.dart';
import '../../l10n/strings.dart';
import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/loader.dart';
import 'batch_screen.dart';
import 'food_cost_calc_screen.dart';
import 'home_shell.dart';
import 'packaging_screen.dart';
import 'pizza_screen.dart';
import 'price_impact_screen.dart';
import 'quick_cost_screen.dart';
import 'recipe_editor_screen.dart';
import 'wastage_screen.dart';

class DashData {
  final CostEngine e;
  final List<Activity> activity;
  final List<PriceChange> changes;
  final Decimal target;
  DashData(this.e, this.activity, this.changes, this.target);

  List<int> get sellable => [
    for (final r in e.recipes.values)
      if (r.sellingPrice != null && r.sellingPrice! > Decimal.zero && !r.isSubRecipe) r.id!,
  ];

  Decimal? get avgFoodCost {
    final ids = sellable;
    if (ids.isEmpty) return null;
    var sum = Decimal.zero;
    for (final id in ids) {
      sum += e.recipeCost(id).analysis.foodCostPct!;
    }
    return M.div(sum, Decimal.fromInt(ids.length));
  }

  /// Recipes over target food cost or with missing costs.
  List<(Recipe, RecipeCost)> get review {
    final out = <(Recipe, RecipeCost)>[];
    for (final r in e.recipes.values) {
      final c = e.recipeCost(r.id!);
      if (!c.complete || c.analysis.overTarget) out.add((r, c));
    }
    return out;
  }
}

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Loader<DashData>(
      load: (s) async => DashData(
        await s.repo.engine(s.bid),
        await s.repo.activity(s.bid, limit: 8),
        await s.repo.priceChanges(s.bid, limit: 5),
        await s.repo.targetPct(s.bid),
      ),
      builder: (context, d) {
        final shell = HomeShell.of(context)!;
        void open(Widget w) => shell.open(context, w);
        final review = d.review;
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
          children: [
            _Hero(),
            Row(
              children: [
                Expanded(
                  child: Text(t('Dashboard'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: context.line),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined, size: 15),
                      const SizedBox(width: 6),
                      Text(fmtDate(DateTime.now()), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.6,
              children: [
                StatCard(
                  label: t('Total Ingredients'),
                  value: '${d.e.ingredients.length}',
                  icon: Icons.shopping_basket_outlined,
                  color: ZColors.blue,
                  onTap: () => shell.go(2),
                ),
                StatCard(
                  label: t('Total Recipes'),
                  value: '${d.e.recipes.length}',
                  icon: Icons.restaurant_menu,
                  color: ZColors.orange,
                  onTap: () => shell.go(1),
                ),
                StatCard(
                  label: t('Average Food Cost'),
                  value: M.percent(d.avgFoodCost),
                  icon: Icons.pie_chart_outline,
                  color: ZColors.green,
                  hint: 'Target ${M.num(d.target)}%',
                  onTap: () => shell.go(3),
                ),
                StatCard(
                  label: t('Recipes to Review'),
                  value: '${review.length}',
                  icon: Icons.fact_check_outlined,
                  color: ZColors.red,
                  onTap: () => shell.go(1),
                ),
              ],
            ),
            SectionTitle(t('Quick Menu')),
            MenuTile(
              icon: Icons.calculate,
              title: t('Quick Cost Calculator'),
              subtitle: t('Item name, prices, instant food cost'),
              onTap: () => open(const QuickCostListScreen()),
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.95,
              children: [
                MenuTile(
                  icon: Icons.shopping_basket,
                  title: t('Ingredients'),
                  subtitle: t('Manage items, prices and units'),
                  onTap: () => shell.go(2),
                ),
                MenuTile(
                  icon: Icons.receipt_long,
                  title: t('Recipe Costing'),
                  subtitle: t('Create recipes and calculate food cost'),
                  onTap: () => shell.go(1),
                ),
                MenuTile(
                  icon: Icons.blender,
                  title: t('Batch Calculator'),
                  subtitle: t('Scale recipes for bulk production'),
                  onTap: () => open(const BatchScreen()),
                ),
                MenuTile(
                  icon: Icons.local_pizza,
                  title: t('Pizza Costing'),
                  subtitle: t('Small, Medium & Large'),
                  onTap: () => open(const PizzaScreen()),
                ),
                MenuTile(
                  icon: Icons.bar_chart_rounded,
                  title: t('Reports'),
                  subtitle: t('View and export reports'),
                  onTap: () => shell.go(3),
                ),
                MenuTile(
                  icon: Icons.settings,
                  title: t('Settings'),
                  subtitle: t('Business, units, sizes and preferences'),
                  onTap: () => shell.go(4),
                ),
                MenuTile(
                  icon: Icons.delete_sweep,
                  title: t('Wastage & Yield'),
                  subtitle: 'Waste %, usable cost',
                  onTap: () => open(const WastageScreen()),
                ),
                MenuTile(
                  icon: Icons.takeout_dining,
                  title: t('Packaging'),
                  subtitle: 'Boxes, cups, tissue',
                  onTap: () => open(const PackagingScreen()),
                ),
                MenuTile(
                  icon: Icons.calculate,
                  title: t('Food Cost Calculator'),
                  subtitle: 'Target % and price',
                  onTap: () => open(const FoodCostCalcScreen()),
                ),
                MenuTile(
                  icon: Icons.trending_up,
                  title: t('Price Impact'),
                  subtitle: 'Price changes and effect',
                  onTap: () => open(const PriceImpactScreen()),
                ),
              ],
            ),
            SectionTitle(t('Cost Alerts')),
            if (review.isEmpty)
              Card(
                child: Padding(padding: const EdgeInsets.all(14), child: Text(t('No alerts. All recipes are within target.'))),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (final (r, c) in review.take(6))
                      ListTile(
                        dense: true,
                        leading: Icon(
                          c.complete ? Icons.trending_up : Icons.warning_amber_rounded,
                          color: c.complete ? ZColors.red : ZColors.amber,
                        ),
                        title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          c.complete
                              ? 'Food cost ${M.percent(c.analysis.foodCostPct)} is above target ${M.percent(c.targetPct)}'
                              : (c.warnings.isNotEmpty ? c.warnings.first : 'Missing information'),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => open(RecipeEditorScreen(recipeId: r.id)),
                      ),
                  ],
                ),
              ),
            SectionTitle(
              t('Recently Updated Prices'),
              trailing: TextButton(onPressed: () => open(const PriceImpactScreen()), child: const Text('View all')),
            ),
            if (d.changes.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(t('Nothing here yet'), style: TextStyle(color: context.dim)),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (final c in d.changes)
                      ListTile(
                        dense: true,
                        leading: Icon(
                          (c.diff ?? Decimal.zero) >= Decimal.zero ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                          color: (c.diff ?? Decimal.zero) > Decimal.zero ? ZColors.red : ZColors.green,
                        ),
                        title: Text(c.itemName, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${M.rs(c.oldPrice)} → ${M.rs(c.newPrice)}  •  ${fmtDate(c.at)}'),
                        trailing: Text('${c.impacts.length} recipes', style: TextStyle(color: context.dim, fontSize: 12)),
                      ),
                  ],
                ),
              ),
            SectionTitle(t('Recent Activity')),
            if (d.activity.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(t('Nothing here yet'), style: TextStyle(color: context.dim)),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (final a in d.activity)
                      ListTile(
                        dense: true,
                        leading: Icon(_icon(a.kind), color: ZColors.orange, size: 20),
                        title: Text(a.text),
                        subtitle: Text(fmtDateTime(a.at)),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  IconData _icon(String k) => switch (k) {
    'ingredient' => Icons.shopping_basket_outlined,
    'recipe' => Icons.receipt_long_outlined,
    'price' => Icons.trending_up,
    'packaging' => Icons.takeout_dining_outlined,
    'wastage' => Icons.delete_sweep_outlined,
    'pizza' => Icons.local_pizza_outlined,
    'quick' => Icons.calculate_outlined,
    _ => Icons.history,
  };
}

class _Hero extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      height: 132,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF1B2D57), Color(0xFF0E1A35)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            bottom: -26,
            child: Icon(Icons.local_pizza_rounded, size: 150, color: ZColors.orange.withValues(alpha: 0.85)),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: 5,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [ZColors.orange, Color(0x00F7811E)]),
                borderRadius: BorderRadius.only(bottomLeft: Radius.circular(20), bottomRight: Radius.circular(20)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 130, 16),
            child: Row(
              children: [
                Container(
                  width: 4,
                  decoration: BoxDecoration(color: ZColors.orange, borderRadius: BorderRadius.circular(2)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        s.business?.name ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: ZColors.orange, fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Flexible(
                        child: Text(
                          t('Restaurant Food Costing & Profit Analysis'),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17, height: 1.2),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
