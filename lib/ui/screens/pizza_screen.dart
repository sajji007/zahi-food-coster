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
import '../widgets/item_picker.dart';
import '../widgets/loader.dart';
import 'recipe_editor_screen.dart';

class _PizzaData {
  final CostEngine e;
  final List<PizzaSize> sizes;
  final List<PizzaFlavour> flavours;
  _PizzaData(this.e, this.sizes, this.flavours);
}

Future<_PizzaData> _load(AppState s) async =>
    _PizzaData(await s.repo.engine(s.bid), await s.repo.pizzaSizes(s.bid), await s.repo.pizzaFlavours(s.bid));

class PizzaScreen extends StatelessWidget {
  const PizzaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Pizza Costing'))),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: ZColors.orange,
        onPressed: () => _addFlavour(context),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Add flavour',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: Loader<_PizzaData>(
        load: _load,
        builder: (context, d) => ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 100),
          children: [
            const PageHeader(icon: Icons.local_pizza_outlined, title: 'Pizza Costing', subtitle: 'Every size costed separately'),
            SectionTitle(
              t('Pizza sizes'),
              trailing: TextButton.icon(
                onPressed: () => _editSize(context, null, d.sizes.length),
                icon: const Icon(Icons.add),
                label: Text(t('Add')),
              ),
            ),
            Card(
              child: Column(
                children: [
                  for (final s in d.sizes)
                    ListTile(
                      leading: const Icon(Icons.circle_outlined, color: ZColors.orange),
                      title: Text('${s.name} • ${M.num(s.inches)} inch', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('Default dough ${M.num(s.doughG)} g'),
                      trailing: const Icon(Icons.edit_outlined, size: 18),
                      onTap: () => _editSize(context, s, s.sort),
                    ),
                ],
              ),
            ),
            SectionTitle(t('Flavours')),
            if (d.flavours.isEmpty)
              const EmptyState(icon: Icons.local_pizza_outlined, text: 'No pizza flavours yet. Add Chicken Fajita, Tikka, Cheese Lover…')
            else
              for (final f in d.flavours) ...[_FlavourCard(f: f, d: d), const SizedBox(height: 10)],
          ],
        ),
      ),
    );
  }

  static Future<void> _editSize(BuildContext context, PizzaSize? s, int sort) async {
    final name = TextEditingController(text: s?.name ?? '');
    final inches = TextEditingController(text: s?.inches.toString() ?? '');
    final dough = TextEditingController(text: s?.doughG.toString() ?? '');
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s == null ? 'New size' : 'Edit size'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: InputDecoration(labelText: t('Name')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: inches,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: t('Inches')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: dough,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: t('Dough weight (g)')),
            ),
          ],
        ),
        actions: [
          if (s != null)
            TextButton(
              onPressed: () => Navigator.pop(c, 'delete'),
              child: Text(t('Delete'), style: const TextStyle(color: ZColors.red)),
            ),
          TextButton(onPressed: () => Navigator.pop(c), child: Text(t('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, 'save'), child: Text(t('Save'))),
        ],
      ),
    );
    if (r == null || !context.mounted) return;
    final st = context.read<AppState>();
    if (r == 'delete') {
      if (!await confirm(context, t('Are you sure?'), 'Delete size ${s!.name}? Recipes already made for it stay.', danger: true)) return;
      await st.repo.deletePizzaSize(st.bid, s.id!);
      st.changed();
      return;
    }
    final i = M.tryParse(inches.text), g = M.tryParse(dough.text);
    if (name.text.trim().isEmpty || i == null || g == null || i <= Decimal.zero || g <= Decimal.zero) {
      toast(context, 'Enter name, inches and dough weight (more than zero)', error: true);
      return;
    }
    await st.repo.savePizzaSize(st.bid, PizzaSize(id: s?.id, name: name.text.trim(), inches: i, doughG: g, sort: sort));
    st.changed();
  }

  static Future<void> _addFlavour(BuildContext context) async {
    final st = context.read<AppState>();
    final name = await askText(context, 'Pizza flavour name');
    if (name == null || !context.mounted) return;
    final e = await st.repo.engine(st.bid);
    RecipeItem? dough;
    if (context.mounted &&
        await confirm(
          context,
          'Dough',
          'Pick the dough (ingredient or dough sub-recipe) to fill each size with its default dough weight?',
          yes: 'Pick dough',
        )) {
      if (!context.mounted) return;
      dough = await pickItem(context, e);
    }
    final cats = await st.repo.categories(st.bid, 'recipe');
    final pizzaCat = cats.where((c) => c.name.toLowerCase() == 'pizza').map((c) => c.id).firstOrNull;
    await st.repo.createPizzaFlavour(st.bid, name, dough: dough, categoryId: pizzaCat);
    st.changed();
    if (context.mounted) toast(context, 'Flavour added. Open each size to add cheese, chicken, toppings and box.');
  }
}

class _FlavourCard extends StatelessWidget {
  final PizzaFlavour f;
  final _PizzaData d;
  const _FlavourCard({required this.f, required this.d});

  @override
  Widget build(BuildContext context) {
    final rs = d.e.recipes.values.where((r) => r.pizzaFlavourId == f.id).toList();
    final bySize = {for (final r in rs) r.pizzaSizeId: r};
    final missing = d.sizes.where((s) => !bySize.containsKey(s.id)).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.local_pizza, color: ZColors.orange),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(f.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (!await confirm(
                      context,
                      t('Are you sure?'),
                      'Delete ${f.name} and its size recipes?',
                      danger: true,
                      yes: t('Delete'),
                    ))
                      return;
                    if (!context.mounted) return;
                    final st = context.read<AppState>();
                    await st.repo.deletePizzaFlavour(st.bid, f.id);
                    st.changed();
                  },
                ),
              ],
            ),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 36,
                dataRowMinHeight: 40,
                dataRowMaxHeight: 48,
                columnSpacing: 16,
                columns: const [
                  DataColumn(label: Text('Size')),
                  DataColumn(label: Text('Total Cost'), numeric: true),
                  DataColumn(label: Text('Price'), numeric: true),
                  DataColumn(label: Text('Food %'), numeric: true),
                  DataColumn(label: Text('Gross'), numeric: true),
                ],
                rows: [
                  for (final s in d.sizes)
                    if (bySize[s.id] != null) _row(context, s, bySize[s.id]!, d.e.recipeCost(bySize[s.id]!.id!)),
                ],
              ),
            ),
            for (final s in missing)
              TextButton.icon(
                icon: const Icon(Icons.add),
                label: Text('Add ${s.name} size'),
                onPressed: () async {
                  final st = context.read<AppState>();
                  await st.repo.saveRecipe(
                    Recipe(
                      businessId: st.bid,
                      name: '${f.name} (${s.name})',
                      sizeLabel: '${s.name} (${M.num(s.inches)} inch)',
                      pizzaFlavourId: f.id,
                      pizzaSizeId: s.id,
                    ),
                    reason: 'Created',
                  );
                  st.changed();
                },
              ),
            Text(
              'Tap a size to edit its ingredients, cheese, toppings, box and price.',
              style: TextStyle(fontSize: 11.5, color: context.dim),
            ),
          ],
        ),
      ),
    );
  }

  DataRow _row(BuildContext context, PizzaSize s, Recipe r, RecipeCost c) {
    final a = c.analysis;
    void open() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecipeEditorScreen(recipeId: r.id)));
    return DataRow(
      cells: [
        DataCell(
          Text('${s.name} ${M.num(s.inches)}"', style: const TextStyle(fontWeight: FontWeight.w700)),
          onTap: open,
        ),
        DataCell(Text('${M.rs(c.totalDirect, places: 0)}${c.complete ? '' : '*'}'), onTap: open),
        DataCell(Text(M.rs(r.sellingPrice, places: 0)), onTap: open),
        DataCell(
          Text(
            M.percent(a.foodCostPct),
            style: TextStyle(color: pctColor(a.foodCostPct, a.targetPct), fontWeight: FontWeight.w700),
          ),
          onTap: open,
        ),
        DataCell(Text(M.rs(a.grossContribution, places: 0)), onTap: open),
      ],
    );
  }
}
