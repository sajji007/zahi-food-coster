import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/costing.dart';
import '../../core/money.dart';
import '../../l10n/strings.dart';
import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/loader.dart';

class PackagingScreen extends StatelessWidget {
  const PackagingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Packaging'))),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: ZColors.orange,
        onPressed: () => _edit(context, null),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text(
          t('Add'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: Loader<(List<Packaging>, Map<int, String>)>(
        load: (s) async => (await s.repo.packaging(s.bid), await s.repo.categoryNames(s.bid)),
        builder: (context, d) {
          final (items, cats) = d;
          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 100),
            children: [
              const PageHeader(icon: Icons.takeout_dining_outlined, title: 'Packaging', subtitle: 'Boxes, cups, tissue, bags'),
              const SizedBox(height: 12),
              if (items.isEmpty)
                const EmptyState(
                  icon: Icons.takeout_dining_outlined,
                  text: 'Add Pizza Box, Burger Box, Fries Box, Sauce Cup, Tissue, Shopping Bag…',
                )
              else
                for (final p in items) ...[
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.takeout_dining, color: ZColors.orange),
                      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(
                        '${M.rs(p.purchasePrice)} / ${M.num(p.purchaseQty)} pcs${cats[p.categoryId] == null ? '' : ' • ${cats[p.categoryId]}'}'
                        '${p.previousPrice == null ? '' : '\nPrevious ${M.rs(p.previousPrice)}'}',
                      ),
                      trailing: Text(
                        p.unitCost == null ? 'Price missing' : '${M.rs(p.unitCost)}\nper pc',
                        textAlign: TextAlign.end,
                        style: TextStyle(fontWeight: FontWeight.w800, color: p.unitCost == null ? ZColors.amber : null),
                      ),
                      onTap: () => _edit(context, p),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
            ],
          );
        },
      ),
    );
  }

  static Future<void> _edit(BuildContext context, Packaging? p) async {
    final s = context.read<AppState>();
    final cats = await s.repo.categories(s.bid, 'packaging');
    if (!context.mounted) return;
    final name = TextEditingController(text: p?.name ?? '');
    final qty = TextEditingController(text: p?.purchaseQty?.toString() ?? '');
    final price = TextEditingController(text: p?.purchasePrice?.toString() ?? '');
    final supplier = TextEditingController(text: p?.supplier ?? '');
    int? cat = p?.categoryId;
    final r = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: StatefulBuilder(
          builder: (c, set) => SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(p == null ? 'New packaging' : 'Edit packaging', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                TextField(
                  controller: name,
                  decoration: InputDecoration(labelText: '${t('Name')} *'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int?>(
                  initialValue: cats.any((x) => x.id == cat) ? cat : null,
                  decoration: InputDecoration(labelText: t('Category')),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('—')),
                    for (final x in cats) DropdownMenuItem(value: x.id, child: Text(x.name)),
                  ],
                  onChanged: (v) => cat = v,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qty,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Pieces bought *'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: price,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Total price (Rs.) *'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: supplier,
                  decoration: InputDecoration(labelText: t('Supplier')),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (p != null)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(c, 'delete'),
                          child: Text(t('Delete'), style: const TextStyle(color: ZColors.red)),
                        ),
                      ),
                    if (p != null) const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(onPressed: () => Navigator.pop(c, 'save'), child: Text(t('Save'))),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (r == null || !context.mounted) return;
    if (r == 'delete') {
      final used = await s.repo.packagingUsedBy(s.bid, p!.id!);
      if (!context.mounted) return;
      if (!await confirm(
        context,
        t('Are you sure?'),
        used.isEmpty ? 'Delete ${p.name}?' : '${p.name} is used in ${used.join(', ')}. Delete anyway?',
        danger: true,
        yes: t('Delete'),
      )) {
        return;
      }
      await s.repo.deletePackaging(s.bid, p.id!);
      s.changed();
      return;
    }
    final q = M.tryParse(qty.text), pr = M.tryParse(price.text);
    if (name.text.trim().isEmpty || q == null || q <= Decimal.zero || pr == null || pr < Decimal.zero) {
      toast(context, 'Enter a name, pieces (more than zero) and price', error: true);
      return;
    }
    final item = Packaging(
      id: p?.id,
      businessId: s.bid,
      name: name.text.trim(),
      categoryId: cat,
      purchaseQty: q,
      purchasePrice: pr,
      previousPrice: p?.previousPrice,
      supplier: supplier.text.trim(),
      notes: p?.notes ?? '',
    );
    await s.repo.savePackaging(item);
    s.changed();
    if (context.mounted) toast(context, t('Saved'));
  }
}
