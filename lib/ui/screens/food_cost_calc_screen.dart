import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/costing.dart';
import '../../core/money.dart';
import '../../l10n/strings.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/loader.dart';

/// Stand-alone Food Cost Calculator (can start from a saved recipe).
class FoodCostCalcScreen extends StatefulWidget {
  const FoodCostCalcScreen({super.key});
  @override
  State<FoodCostCalcScreen> createState() => _FoodCostCalcScreenState();
}

class _FoodCostCalcScreenState extends State<FoodCostCalcScreen> {
  final food = TextEditingController();
  final price = TextEditingController();
  final custom = TextEditingController();
  final labour = TextEditingController();
  final elec = TextEditingController();
  final gas = TextEditingController();
  final over = TextEditingController();
  final pack = TextEditingController();
  Decimal target = Decimal.fromInt(30);
  bool isCustom = false;

  @override
  Widget build(BuildContext context) {
    final f = M.tryParse(food.text);
    final tgt = isCustom ? M.tryParse(custom.text) : target;
    var extra = Decimal.zero;
    for (final c in [labour, elec, gas, over, pack]) {
      extra += M.tryParse(c.text) ?? Decimal.zero;
    }
    final a = f == null
        ? null
        : FoodCostAnalysis.compute(foodCost: f, totalDirect: f + extra, sellingPrice: M.tryParse(price.text), targetPct: tgt);
    return Scaffold(
      appBar: AppBar(title: Text(t('Food Cost Calculator'))),
      body: Loader<CostEngine>(
        load: (s) => s.repo.engine(s.bid),
        builder: (context, e) => ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 30),
          children: [
            const PageHeader(icon: Icons.calculate_outlined, title: 'Food Cost Calculator', subtitle: 'Price for your target food cost %'),
            const SizedBox(height: 12),
            if (e.recipes.isNotEmpty)
              DropdownButtonFormField<int>(
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Fill from recipe (optional)'),
                items: [for (final r in e.recipes.values) DropdownMenuItem(value: r.id, child: Text(r.name))],
                onChanged: (id) {
                  final c = e.recipeCost(id!);
                  final r = e.recipes[id]!;
                  setState(() {
                    food.text = c.foodCost.round(scale: 2).toString();
                    price.text = r.sellingPrice?.toString() ?? '';
                    pack.text = c.packagingCost == Decimal.zero ? '' : c.packagingCost.round(scale: 2).toString();
                    labour.text = elec.text = gas.text = '';
                    over.text = c.otherCost == Decimal.zero ? '' : c.otherCost.round(scale: 2).toString();
                  });
                },
              ),
            const SizedBox(height: 10),
            _n(food, 'Food cost (ingredients only) Rs. *'),
            const SizedBox(height: 10),
            _n(price, '${t('Selling Price')} Rs.'),
            const SizedBox(height: 12),
            Text(t('Target Food Cost %'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final p in [25, 30, 35, 40, 45])
                  ChoiceChip(
                    label: Text('$p%'),
                    selected: !isCustom && target == Decimal.fromInt(p),
                    onSelected: (_) => setState(() {
                      isCustom = false;
                      target = Decimal.fromInt(p);
                    }),
                  ),
                ChoiceChip(label: Text(t('Custom')), selected: isCustom, onSelected: (_) => setState(() => isCustom = true)),
              ],
            ),
            if (isCustom) ...[const SizedBox(height: 8), _n(custom, 'Custom target %')],
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Optional direct costs (packaging, labour, electricity, gas, overheads)'),
              children: [
                _n(pack, 'Packaging Rs.'),
                const SizedBox(height: 8),
                _n(labour, 'Direct labour Rs.'),
                const SizedBox(height: 8),
                _n(elec, 'Electricity Rs.'),
                const SizedBox(height: 8),
                _n(gas, 'Gas Rs.'),
                const SizedBox(height: 8),
                _n(over, 'Other production overheads Rs.'),
                const SizedBox(height: 8),
              ],
            ),
            const SizedBox(height: 8),
            if (a != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      if (a.overTarget)
                        WarningBox([
                          'Food cost ${M.percent(a.foodCostPct)} is above your target ${M.percent(a.targetPct)}',
                        ], title: 'Over target'),
                      KV('Actual Food Cost', M.rs(a.foodCost), bold: true),
                      KV('Target Food Cost', M.rs(a.targetFoodCost)),
                      KV(t('Food Cost %'), M.percent(a.foodCostPct), bold: true, color: pctColor(a.foodCostPct, a.targetPct)),
                      KV(t('Suggested Selling Price'), M.rs(a.suggestedPrice), bold: true, color: ZColors.orange),
                      KV(
                        'Cost Difference',
                        M.rs(a.costDifference),
                        color: a.costDifference == null ? null : (a.costDifference! > Decimal.zero ? ZColors.red : ZColors.green),
                      ),
                      const Divider(),
                      KV(t('Total Direct Cost'), M.rs(a.totalDirect)),
                      KV(t('Gross Contribution'), M.rs(a.grossContribution), bold: true, color: ZColors.green),
                    ],
                  ),
                ),
              )
            else
              Text('Enter the food cost to see results.', style: TextStyle(color: context.dim)),
            const SizedBox(height: 10),
            Text(
              'Food Cost % = Food Cost ÷ Selling Price × 100.\nSuggested Price = Food Cost ÷ Target %.\nGross Contribution = Selling Price − Total Direct Cost (not net profit).',
              style: TextStyle(fontSize: 11.5, color: context.dim),
            ),
          ],
        ),
      ),
    );
  }

  Widget _n(TextEditingController c, String l) => TextField(
    controller: c,
    onChanged: (_) => setState(() {}),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: l),
  );
}
