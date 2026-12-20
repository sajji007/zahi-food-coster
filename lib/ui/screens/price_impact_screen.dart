import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/repo.dart';
import '../../l10n/strings.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/loader.dart';

/// Every price change with the recipes it affected (old vs new cost).
/// Values are stored at the time of the change, so they never shift later.
class PriceImpactScreen extends StatelessWidget {
  const PriceImpactScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Price Impact'))),
      body: Loader<List<PriceChange>>(
        load: (s) => s.repo.priceChanges(s.bid),
        builder: (context, list) => ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 30),
          children: [
            const PageHeader(icon: Icons.trending_up, title: 'Price Impact', subtitle: 'How price changes moved recipe costs'),
            const SizedBox(height: 12),
            if (list.isEmpty)
              const EmptyState(
                icon: Icons.trending_flat,
                text: 'No price changes yet. When you update an ingredient or packaging price, its effect shows here.',
              ),
            for (final c in list) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            (c.diff ?? Decimal.zero) > Decimal.zero ? Icons.arrow_upward : Icons.arrow_downward,
                            color: (c.diff ?? Decimal.zero) > Decimal.zero ? ZColors.red : ZColors.green,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(c.itemName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          ),
                          Text(fmtDate(c.at), style: TextStyle(color: context.dim, fontSize: 12)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Price ${M.rs(c.oldPrice)} → ${M.rs(c.newPrice)}  (${c.diff == null ? '—' : '${c.diff! > Decimal.zero ? '+' : ''}${M.rs(c.diff)}'})',
                      ),
                      Text(
                        'Unit cost ${M.unitRs(c.oldUnitCost)} → ${M.unitRs(c.newUnitCost)} ${c.unitLabel.contains('per') ? c.unitLabel.substring(c.unitLabel.indexOf('per')) : ''}',
                        style: TextStyle(color: context.dim, fontSize: 12),
                      ),
                      if (c.impacts.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('No recipes affected', style: TextStyle(color: context.dim)),
                        )
                      else ...[
                        const Divider(),
                        for (final i in c.impacts)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(i.recipeName, style: const TextStyle(fontWeight: FontWeight.w600)),
                                ),
                                Text('${M.rs(i.oldCost)} → ${M.rs(i.newCost)}', style: const TextStyle(fontSize: 12.5)),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 70,
                                  child: Text(
                                    i.newPct == null ? '' : M.percent(i.newPct),
                                    textAlign: TextAlign.end,
                                    style: TextStyle(fontWeight: FontWeight.w800, color: i.overTarget ? ZColors.red : ZColors.green),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (c.impacts.any((i) => i.overTarget))
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: Text('Red = now above target food cost', style: TextStyle(color: ZColors.red, fontSize: 12)),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}
