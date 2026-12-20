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
import 'ingredient_edit_screen.dart';

class IngredientsScreen extends StatefulWidget {
  const IngredientsScreen({super.key});
  @override
  State<IngredientsScreen> createState() => _IngredientsScreenState();
}

class _IngredientsScreenState extends State<IngredientsScreen> {
  String q = '';
  int? cat;

  @override
  Widget build(BuildContext context) {
    return Loader<(List<Ingredient>, List<Category>)>(
      load: (s) async => (await s.repo.ingredients(s.bid), await s.repo.categories(s.bid, 'ingredient')),
      builder: (context, d) {
        final (items, cats) = d;
        final catName = {for (final c in cats) c.id: c.name};
        final ql = q.toLowerCase();
        final shown = items
            .where((i) => cat == null || i.categoryId == cat)
            .where(
              (i) =>
                  ql.isEmpty ||
                  i.name.toLowerCase().contains(ql) ||
                  i.supplier.toLowerCase().contains(ql) ||
                  i.brand.toLowerCase().contains(ql),
            )
            .toList();
        final counts = <int, int>{};
        for (final i in items) {
          if (i.categoryId != null) counts[i.categoryId!] = (counts[i.categoryId!] ?? 0) + 1;
        }
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
              child: PageHeader(
                icon: Icons.inventory_2_outlined,
                title: t('Ingredients'),
                subtitle: 'Raw materials, prices and suppliers',
                action: FilledButton.icon(onPressed: () => _open(context, null), icon: const Icon(Icons.add), label: Text(t('Add'))),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: TextField(
                onChanged: (v) => setState(() => q = v),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: '${t('Search ingredient')} (Flour, Cheese, Chicken)',
                ),
              ),
            ),
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text('${t('All')} (${items.length})'),
                      selected: cat == null,
                      onSelected: (_) => setState(() => cat = null),
                    ),
                  ),
                  for (final c in cats.where((c) => (counts[c.id] ?? 0) > 0))
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text('${c.name} (${counts[c.id]})'),
                        selected: cat == c.id,
                        onSelected: (_) => setState(() => cat = c.id),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? ListView(
                      children: [
                        EmptyState(
                          icon: Icons.shopping_basket_outlined,
                          text: items.isEmpty
                              ? 'No ingredients yet. Add flour, cheese, chicken and others with their purchase price.'
                              : 'No ingredient matches your search.',
                          action: items.isEmpty
                              ? FilledButton.icon(
                                  onPressed: () => _open(context, null),
                                  icon: const Icon(Icons.add),
                                  label: Text(t('Add Ingredient')),
                                )
                              : null,
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 90),
                      itemCount: shown.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (c, k) => IngredientCard(
                        ing: shown[k],
                        category: catName[shown[k].categoryId],
                        onEdit: () => _open(context, shown[k].id),
                        onPurchase: () => addPurchase(context, shown[k]),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  void _open(BuildContext context, int? id) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => IngredientEditScreen(ingredientId: id)));
}

class IngredientCard extends StatelessWidget {
  final Ingredient ing;
  final String? category;
  final VoidCallback onEdit;
  final VoidCallback onPurchase;
  const IngredientCard({super.key, required this.ing, this.category, required this.onEdit, required this.onPurchase});

  @override
  Widget build(BuildContext context) {
    final c = CostEngine.ingredientCostOf(ing);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ItemThumb(ing.imagePath, fallback: Icons.shopping_basket_outlined, size: 64),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            ing.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (category != null) ...[const SizedBox(width: 6), Pill(category!, color: _catColor(category!))],
                      ],
                    ),
                    const SizedBox(height: 4),
                    _line(
                      context,
                      Icons.shopping_cart_outlined,
                      ing.purchasePrice == null
                          ? 'No price yet'
                          : '${M.rs(ing.purchasePrice)} / ${M.num(ing.purchaseQty)} ${Units.short(ing.purchaseUnit)}',
                    ),
                    _line(
                      context,
                      Icons.layers_outlined,
                      c.ok ? Repo.unitCostLabel(c) : (c.error ?? ''),
                      color: c.ok ? null : ZColors.amber,
                    ),
                    if (c.ok && c.yieldPct != null && c.yieldPct! < M.hundred)
                      _line(context, Icons.content_cut, 'Yield ${M.percent(c.yieldPct)} (waste ${M.percent(c.wastePct)})'),
                    if (ing.supplier.isNotEmpty) _line(context, Icons.local_shipping_outlined, ing.supplier),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Column(
                children: [
                  IconButton.outlined(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 18), tooltip: t('Edit')),
                  const SizedBox(height: 4),
                  IconButton.filled(
                    onPressed: onPurchase,
                    style: IconButton.styleFrom(backgroundColor: ZColors.orange),
                    icon: const Icon(Icons.add_shopping_cart, size: 18, color: Colors.white),
                    tooltip: t('Add Purchase'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(BuildContext context, IconData i, String s, {Color? color}) => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Row(
      children: [
        Icon(i, size: 14, color: color ?? context.dim),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            s,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: color),
          ),
        ),
      ],
    ),
  );

  static Color _catColor(String n) {
    const m = {'Dairy': ZColors.blue, 'Meat': ZColors.red, 'Dry': ZColors.amber, 'Sauces': ZColors.purple, 'Vegetables': ZColors.green};
    return m[n] ?? ZColors.orange;
  }
}

/// "Add Purchase": records a new purchase (price, quantity, usable quantity)
/// for an ingredient. The old price is kept in history.
Future<void> addPurchase(BuildContext context, Ingredient ing) async {
  final s = context.read<AppState>();
  final qty = TextEditingController(text: M.num(ing.purchaseQty).replaceAll(',', '').replaceAll('—', ''));
  final price = TextEditingController();
  final usable = TextEditingController();
  final supplier = TextEditingController(text: ing.supplier);
  var unit = ing.purchaseUnit;
  var date = DateTime.now();
  final form = GlobalKey<FormState>();
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: StatefulBuilder(
        builder: (c, set) {
          final units = Units.usableUnits(ing.baseUnit, ing.conversions);
          if (!units.contains(unit)) units.add(unit);
          return SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('${t('Add Purchase')}: ${ing.name}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(
                    'Last: ${M.rs(ing.purchasePrice)} / ${M.num(ing.purchaseQty)} ${Units.short(ing.purchaseUnit)}',
                    style: TextStyle(color: c.dim),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: NumField(controller: qty, label: t('Purchase quantity'), required: true, allowZero: false),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 120,
                        child: DropdownButtonFormField<String>(
                          initialValue: unit,
                          decoration: const InputDecoration(labelText: 'Unit'),
                          items: [for (final u in units) DropdownMenuItem(value: u, child: Text(Units.label(u)))],
                          onChanged: (v) => set(() => unit = v!),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  NumField(controller: price, label: '${t('Purchase Price')} (Rs.)', required: true),
                  const SizedBox(height: 10),
                  NumField(controller: usable, label: '${t('Usable quantity')} (optional, after cleaning)'),
                  const SizedBox(height: 10),
                  TextField(
                    controller: supplier,
                    decoration: InputDecoration(labelText: t('Supplier')),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text('${t('Purchase date')}: ${fmtDate(date)}'),
                    onPressed: () async {
                      final d = await showDatePicker(context: c, initialDate: date, firstDate: DateTime(2015), lastDate: DateTime(2100));
                      if (d != null) set(() => date = d);
                    },
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      if (!form.currentState!.validate()) return;
                      final u = M.tryParse(usable.text);
                      final q = M.tryParse(qty.text)!;
                      if (u != null && (u > q || u <= Decimal.zero)) {
                        toast(c, 'Usable quantity must be more than zero and not more than purchase quantity', error: true);
                        return;
                      }
                      Navigator.pop(c, true);
                    },
                    child: Text(t('Save')),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
  if (ok != true) return;
  final copy = ing.copy()
    ..purchaseQty = M.tryParse(qty.text)
    ..purchaseUnit = unit
    ..purchasePrice = M.tryParse(price.text)
    ..usableQty = M.tryParse(usable.text)
    ..supplier = supplier.text.trim()
    ..purchaseDate = date;
  final check = CostEngine.ingredientCostOf(copy);
  if (!check.ok) {
    if (context.mounted) toast(context, check.error ?? 'Check the values', error: true);
    return;
  }
  final before = await s.repo.priceChanges(s.bid, limit: 1);
  await s.repo.saveIngredient(copy, newPurchase: true);
  final after = await s.repo.priceChanges(s.bid, limit: 1);
  s.changed();
  if (!context.mounted) return;
  if (after.isNotEmpty && (before.isEmpty || after.first.id != before.first.id) && after.first.impacts.isNotEmpty) {
    toast(context, 'Purchase saved. ${after.first.impacts.length} recipe(s) changed cost. See Price Impact.');
  } else {
    toast(context, 'Purchase saved');
  }
}
