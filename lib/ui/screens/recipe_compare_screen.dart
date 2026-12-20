import 'package:material_ui/material_ui.dart';

import '../../core/costing.dart';
import '../../core/money.dart';
import '../../l10n/strings.dart';
import '../theme.dart';
import '../widgets/loader.dart';

class RecipeCompareScreen extends StatelessWidget {
  final List<int> ids;
  const RecipeCompareScreen({super.key, required this.ids});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Compare'))),
      body: Loader<CostEngine>(
        load: (s) => s.repo.engine(s.bid),
        builder: (context, e) {
          final rs = [
            for (final id in ids)
              if (e.recipes.containsKey(id)) e.recipes[id]!,
          ];
          final cs = [for (final r in rs) e.recipeCost(r.id!)];
          Widget row(String label, String Function(Recipe r, RecipeCost c) f, {bool bold = false}) => Row(
            children: [
              SizedBox(
                width: 130,
                child: Text(label, style: TextStyle(color: context.dim, fontSize: 12.5)),
              ),
              for (var k = 0; k < rs.length; k++)
                SizedBox(
                  width: 120,
                  child: Text(
                    f(rs[k], cs[k]),
                    textAlign: TextAlign.end,
                    style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600),
                  ),
                ),
            ],
          );
          return SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            scrollDirection: Axis.horizontal,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    row('', (r, c) => r.name, bold: true),
                    const Divider(),
                    for (final w in [
                      row(t('Total Food Cost'), (r, c) => M.rs(c.foodCost)),
                      row(t('Packaging Cost'), (r, c) => M.rs(c.packagingCost)),
                      row(t('Other Direct Costs'), (r, c) => M.rs(c.otherCost)),
                      row(t('Total Direct Cost'), (r, c) => M.rs(c.totalDirect), bold: true),
                      row(t('Selling Price'), (r, c) => M.rs(r.sellingPrice)),
                      row(t('Food Cost %'), (r, c) => M.percent(c.analysis.foodCostPct), bold: true),
                      row(t('Gross Contribution'), (r, c) => M.rs(c.analysis.grossContribution), bold: true),
                      row(t('Suggested Selling Price'), (r, c) => M.rs(c.analysis.suggestedPrice)),
                      row(t('Cost per serving'), (r, c) => M.rs(c.costPerServing)),
                      row('Complete', (r, c) => c.complete ? 'Yes' : 'Missing info'),
                    ])
                      Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: w),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
