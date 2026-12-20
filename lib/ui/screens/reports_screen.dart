import 'package:decimal/decimal.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/costing.dart';
import '../../core/money.dart';
import '../../data/reports.dart';
import '../../data/repo.dart';
import '../../l10n/strings.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/loader.dart';
import 'report_view_screen.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  int? cat;

  @override
  Widget build(BuildContext context) {
    return Loader<(CostEngine, List<Category>, Map<int, String>)>(
      load: (s) async => (await s.repo.engine(s.bid), await s.repo.categories(s.bid, 'recipe'), await s.repo.categoryNames(s.bid)),
      builder: (context, d) {
        final (e, cats, catNames) = d;
        final rs = e.recipes.values
            .where((r) => !r.isSubRecipe && r.sellingPrice != null && r.sellingPrice! > Decimal.zero)
            .where((r) => cat == null || r.categoryId == cat)
            .toList();
        final costs = {for (final r in rs) r.id!: e.recipeCost(r.id!)};
        var food = Decimal.zero, sell = Decimal.zero, gross = Decimal.zero;
        for (final r in rs) {
          food += costs[r.id]!.foodCost;
          sell += r.sellingPrice!;
          gross += costs[r.id]!.analysis.grossContribution!;
        }
        final avg = sell > Decimal.zero ? M.pct(food, sell) : null;
        final byGross = [...rs]
          ..sort((a, b) => costs[b.id]!.analysis.grossContribution!.compareTo(costs[a.id]!.analysis.grossContribution!));
        final highFc = rs.where((r) => costs[r.id]!.analysis.overTarget).toList()
          ..sort((a, b) => costs[b.id]!.analysis.foodCostPct!.compareTo(costs[a.id]!.analysis.foodCostPct!));
        final dist = _distribution(e, rs, catNames);

        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 30),
          children: [
            PageHeader(icon: Icons.insights, title: t('Reports'), subtitle: 'Food cost %, profit and performance'),
            const SizedBox(height: 10),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(label: Text(t('All')), selected: cat == null, onSelected: (_) => setState(() => cat = null)),
                  ),
                  for (final c in cats)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(label: Text(c.name), selected: cat == c.id, onSelected: (_) => setState(() => cat = c.id)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.6,
              children: [
                StatCard(label: t('Total Food Cost'), value: M.rs(food, places: 0), icon: Icons.restaurant, color: ZColors.orange),
                StatCard(label: t('Total Selling Value'), value: M.rs(sell, places: 0), icon: Icons.sell_outlined, color: ZColors.blue),
                StatCard(label: t('Average Food Cost'), value: M.percent(avg), icon: Icons.pie_chart, color: ZColors.purple),
                StatCard(label: t('Gross Contribution'), value: M.rs(gross, places: 0), icon: Icons.savings_outlined, color: ZColors.green),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Totals add one portion of each priced recipe (current costs).',
                style: TextStyle(fontSize: 11, color: context.dim),
              ),
            ),
            if (rs.isEmpty)
              const EmptyState(icon: Icons.bar_chart, text: 'Add recipes with a selling price to see charts.')
            else ...[
              SectionTitle(t('Recipe Cost Comparison')),
              Card(
                child: Padding(padding: const EdgeInsets.fromLTRB(8, 16, 12, 8), child: _bar(context, byGross.take(6).toList(), costs)),
              ),
              SectionTitle(t('Ingredient Cost Distribution')),
              Card(
                child: Padding(padding: const EdgeInsets.all(12), child: _pie(context, dist)),
              ),
              SectionTitle(t('Top Recipes')),
              _table(context, byGross.take(5).toList(), costs),
              if (highFc.isNotEmpty) ...[SectionTitle(t('High Food Cost Recipes')), _table(context, highFc.take(5).toList(), costs)],
            ],
            SectionTitle('All reports'),
            for (final k in ReportKind.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: ZColors.orange.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.description_outlined, color: ZColors.orange),
                    ),
                    title: Text(k.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(k.desc),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReportViewScreen(kind: k))),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Map<String, Decimal> _distribution(CostEngine e, List<Recipe> rs, Map<int, String> catNames) {
    final m = <String, Decimal>{};
    for (final r in rs) {
      for (final l in e.recipeCost(r.id!).lines) {
        if (l.cost == null) continue;
        final key = l.type == 'recipe' ? 'Sub-recipes' : (catNames[e.ingredients[l.refId]?.categoryId] ?? 'Other');
        m[key] = (m[key] ?? Decimal.zero) + l.cost!;
      }
    }
    return m;
  }

  Widget _bar(BuildContext context, List<Recipe> rs, Map<int, RecipeCost> costs) {
    double maxY = 0;
    for (final r in rs) {
      final v = r.sellingPrice!.toDouble();
      if (v > maxY) maxY = v;
    }
    return Column(
      children: [
        SizedBox(
          height: 210,
          child: BarChart(
            BarChartData(
              maxY: maxY * 1.15,
              gridData: FlGridData(drawVerticalLine: false, getDrawingHorizontalLine: (_) => FlLine(color: context.line, strokeWidth: 0.6)),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40,
                    getTitlesWidget: (v, m) => Text(v.toInt().toString(), style: TextStyle(fontSize: 9, color: context.dim)),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 34,
                    getTitlesWidget: (v, m) {
                      final i = v.toInt();
                      if (i < 0 || i >= rs.length) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: SizedBox(
                          width: 56,
                          child: Text(
                            rs[i].name,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 9),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < rs.length; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: 3,
                    barRods: [
                      BarChartRodData(
                        toY: costs[rs[i].id]!.totalDirect.toDouble(),
                        color: ZColors.orange,
                        width: 11,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      BarChartRodData(
                        toY: rs[i].sellingPrice!.toDouble(),
                        color: ZColors.blue,
                        width: 11,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [_legend(ZColors.orange, 'Total cost (Rs.)'), const SizedBox(width: 16), _legend(ZColors.blue, 'Selling price (Rs.)')],
        ),
      ],
    );
  }

  Widget _legend(Color c, String s) => Row(
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
      ),
      const SizedBox(width: 5),
      Text(s, style: const TextStyle(fontSize: 11.5)),
    ],
  );

  Widget _pie(BuildContext context, Map<String, Decimal> dist) {
    final entries = dist.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    var total = Decimal.zero;
    for (final e in entries) {
      total += e.value;
    }
    if (total == Decimal.zero) return const Text('No costed ingredients yet');
    final top = entries.take(6).toList();
    final rest = entries.skip(6).fold(Decimal.zero, (a, e) => a + e.value);
    if (rest > Decimal.zero) top.add(MapEntry('Others', rest));
    return Row(
      children: [
        SizedBox(
          width: 140,
          height: 140,
          child: PieChart(
            PieChartData(
              sectionsSpace: 1.5,
              centerSpaceRadius: 22,
              sections: [
                for (var i = 0; i < top.length; i++)
                  PieChartSectionData(
                    value: top[i].value.toDouble(),
                    color: ZColors.chart[i % ZColors.chart.length],
                    radius: 46,
                    title: '${M.pct(top[i].value, total).round().toBigInt()}%',
                    titleStyle: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w700),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < top.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(color: ZColors.chart[i % ZColors.chart.length], borderRadius: BorderRadius.circular(3)),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('${top[i].key} – ${M.percent(M.pct(top[i].value, total))}', style: const TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _table(BuildContext context, List<Recipe> rs, Map<int, RecipeCost> costs) => Card(
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 14,
        headingRowHeight: 36,
        dataRowMinHeight: 36,
        dataRowMaxHeight: 44,
        columns: const [
          DataColumn(label: Text('#')),
          DataColumn(label: Text('Recipe')),
          DataColumn(label: Text('Cost'), numeric: true),
          DataColumn(label: Text('Price'), numeric: true),
          DataColumn(label: Text('Food %'), numeric: true),
          DataColumn(label: Text('Gross'), numeric: true),
        ],
        rows: [
          for (var i = 0; i < rs.length; i++)
            DataRow(
              cells: [
                DataCell(Text('${i + 1}')),
                DataCell(Text(rs[i].name)),
                DataCell(Text(M.rs(costs[rs[i].id]!.totalDirect, places: 0))),
                DataCell(Text(M.rs(rs[i].sellingPrice, places: 0))),
                DataCell(
                  Text(
                    M.percent(costs[rs[i].id]!.analysis.foodCostPct),
                    style: TextStyle(color: pctColor(costs[rs[i].id]!.analysis.foodCostPct, costs[rs[i].id]!.targetPct)),
                  ),
                ),
                DataCell(
                  Text(
                    M.rs(costs[rs[i].id]!.analysis.grossContribution, places: 0),
                    style: const TextStyle(color: ZColors.green, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
        ],
      ),
    ),
  );
}
