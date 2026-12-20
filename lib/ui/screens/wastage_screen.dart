import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/costing.dart';
import '../../core/money.dart';
import '../../core/units.dart';
import '../../data/repo.dart';
import '../../l10n/strings.dart';
import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/loader.dart';

class WastageScreen extends StatefulWidget {
  const WastageScreen({super.key});
  @override
  State<WastageScreen> createState() => _WastageScreenState();
}

class _WastageScreenState extends State<WastageScreen> {
  final purchased = TextEditingController();
  final usable = TextEditingController();
  final cost = TextEditingController();
  final itemName = TextEditingController();
  String unit = 'kg';
  int? ingId;

  @override
  Widget build(BuildContext context) {
    final p = M.tryParse(purchased.text), u = M.tryParse(usable.text);
    final res = p != null && u != null ? WastageResult.compute(purchased: p, usable: u, totalCost: M.tryParse(cost.text)) : null;
    return Scaffold(
      appBar: AppBar(title: Text(t('Wastage & Yield'))),
      body: Loader<(List<Ingredient>, List<WastageRecord>)>(
        load: (s) async => (await s.repo.ingredients(s.bid), await s.repo.wastage(s.bid)),
        builder: (context, d) {
          final (ings, recs) = d;
          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 30),
            children: [
              const PageHeader(icon: Icons.delete_sweep_outlined, title: 'Wastage & Yield', subtitle: 'Find the real usable cost'),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                initialValue: ingId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Ingredient (optional)'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('— Other / type a name —')),
                  for (final i in ings) DropdownMenuItem(value: i.id, child: Text(i.name)),
                ],
                onChanged: (v) => setState(() {
                  ingId = v;
                  final i = ings.where((x) => x.id == v).firstOrNull;
                  if (i != null) {
                    itemName.text = i.name;
                    unit = i.purchaseUnit;
                    purchased.text = i.purchaseQty?.toString() ?? '';
                    cost.text = i.purchasePrice?.toString() ?? '';
                    usable.text = i.usableQty?.toString() ?? '';
                  }
                }),
              ),
              if (ingId == null) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: itemName,
                  decoration: const InputDecoration(labelText: 'Item name (e.g. Chicken)'),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _num(purchased, t('Purchased quantity'))),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 110,
                    child: DropdownButtonFormField<String>(
                      initialValue: Units.allCodes.contains(unit) ? unit : 'kg',
                      items: [for (final x in Units.allCodes) DropdownMenuItem(value: x, child: Text(Units.label(x)))],
                      onChanged: (v) => setState(() => unit = v!),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _num(usable, '${t('Usable quantity')} (${Units.label(unit)})'),
              const SizedBox(height: 10),
              _num(cost, '${t('Total purchase cost')} (Rs.)'),
              const SizedBox(height: 12),
              if (res != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: res.error != null && res.wastePct == Decimal.zero && res.yieldPct == Decimal.zero
                        ? WarningBox([res.error!])
                        : Column(
                            children: [
                              KV('Waste quantity', '${M.num(res.wasteQty)} ${Units.short(unit)}', bold: true),
                              KV(t('Waste %'), M.percent(res.wastePct), color: ZColors.red),
                              KV(t('Yield'), M.percent(res.yieldPct), color: ZColors.green),
                              KV('Purchase cost per ${Units.short(unit)}', M.rs(res.purchaseUnitCost)),
                              KV(
                                '${t('Usable unit cost')} per ${Units.short(unit)}',
                                M.rs(res.usableUnitCost),
                                bold: true,
                                color: ZColors.orange,
                              ),
                              if (res.error != null) WarningBox([res.error!]),
                            ],
                          ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Waste is counted once: when you apply it to the ingredient, recipes use the usable cost and recipe quantities are the cleaned (usable) weight.',
                  style: TextStyle(fontSize: 11.5, color: context.dim),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: res == null || res.wastePct == Decimal.zero && res.yieldPct == Decimal.zero
                          ? null
                          : () => _saveRecord(res),
                      icon: const Icon(Icons.bookmark_add_outlined),
                      label: const Text('Save record'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: ingId == null || res == null || res.usableUnitCost == null ? null : () => _apply(ings),
                      icon: const Icon(Icons.check),
                      label: const Text('Apply to item'),
                    ),
                  ),
                ],
              ),
              SectionTitle('Saved wastage records'),
              if (recs.isEmpty)
                Text(t('Nothing here yet'), style: TextStyle(color: context.dim))
              else
                Card(
                  child: Column(
                    children: [
                      for (final w in recs.take(50))
                        ListTile(
                          dense: true,
                          title: Text(w.itemName, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('${fmtDate(w.date)} • ${M.num(w.purchasedQty)} → ${M.num(w.usableQty)} ${Units.short(w.unit)}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                M.percent(M.pct(w.purchasedQty - w.usableQty, w.purchasedQty)),
                                style: const TextStyle(color: ZColors.red, fontWeight: FontWeight.w700),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 18),
                                onPressed: () async {
                                  if (!await confirm(context, t('Are you sure?'), 'Delete this record?', danger: true)) return;
                                  if (!context.mounted) return;
                                  final s = context.read<AppState>();
                                  await s.repo.deleteWastage(s.bid, w.id!);
                                  s.changed();
                                },
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _num(TextEditingController c, String label) => TextField(
    controller: c,
    onChanged: (_) => setState(() {}),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: label),
  );

  Future<void> _saveRecord(WastageResult res) async {
    final s = context.read<AppState>();
    final name = itemName.text.trim();
    if (name.isEmpty) {
      toast(context, 'Enter an item name', error: true);
      return;
    }
    if (res.error != null && res.usableUnitCost == null && res.wasteQty == Decimal.zero) {
      toast(context, res.error!, error: true);
      return;
    }
    await s.repo.addWastage(
      s.bid,
      WastageRecord(
        ingredientId: ingId,
        itemName: name,
        date: DateTime.now(),
        purchasedQty: M.tryParse(purchased.text)!,
        usableQty: M.tryParse(usable.text)!,
        unit: unit,
        totalCost: M.tryParse(cost.text),
      ),
    );
    s.changed();
    if (mounted) toast(context, t('Saved'));
  }

  /// Puts the usable quantity on the ingredient so recipes use the real cost.
  Future<void> _apply(List<Ingredient> ings) async {
    final s = context.read<AppState>();
    final i = ings.firstWhere((x) => x.id == ingId).copy();
    final ok = await confirm(
      context,
      'Apply to ${i.name}?',
      'Purchase ${purchased.text} ${Units.label(unit)} for Rs. ${cost.text}, usable ${usable.text}. Recipes using ${i.name} will update.',
    );
    if (!ok) return;
    i
      ..purchaseQty = M.tryParse(purchased.text)
      ..purchaseUnit = unit
      ..purchasePrice = M.tryParse(cost.text)
      ..usableQty = M.tryParse(usable.text);
    final c = CostEngine.ingredientCostOf(i);
    if (!c.ok) {
      if (mounted) toast(context, c.error ?? 'Check values', error: true);
      return;
    }
    await s.repo.saveIngredient(i);
    s.changed();
    if (mounted) toast(context, 'Applied. ${i.name} now costs ${Repo.unitCostLabel(c)}');
  }
}
