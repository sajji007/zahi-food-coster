import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/costing.dart';
import '../../core/money.dart';
import '../../core/units.dart';
import '../../data/repo.dart';
import '../../l10n/strings.dart';
import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/item_picker.dart';

/// Create / edit a recipe with live costing.
class RecipeEditorScreen extends StatefulWidget {
  final int? recipeId;

  /// Pre-filled new recipe (used by the batch calculator).
  final Recipe? draft;
  const RecipeEditorScreen({super.key, this.recipeId, this.draft});
  @override
  State<RecipeEditorScreen> createState() => _RecipeEditorScreenState();
}

class _RecipeEditorScreenState extends State<RecipeEditorScreen> with SingleTickerProviderStateMixin {
  late TabController tabs = TabController(length: 4, vsync: this);
  CostEngine? e;
  Recipe? r;
  List<Category> cats = [];
  List<Snapshot> history = [];
  bool dirty = false;
  bool saving = false;
  Decimal target = Decimal.fromInt(35);

  final name = TextEditingController();
  final size = TextEditingController();
  final outQty = TextEditingController();
  final servings = TextEditingController();
  final price = TextEditingController();
  final targetCtl = TextEditingController();
  final instructions = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = context.read<AppState>();
    e = await s.repo.engine(s.bid);
    cats = await s.repo.categories(s.bid, 'recipe');
    target = await s.repo.targetPct(s.bid);
    if (widget.recipeId != null) {
      r = e!.recipes[widget.recipeId]?.copy();
      history = await s.repo.snapshots(s.bid, recipeId: widget.recipeId);
    }
    r ??= widget.draft?.copy() ?? Recipe(businessId: s.bid, name: '');
    final x = r!;
    name.text = x.name;
    size.text = x.sizeLabel;
    outQty.text = x.outputQty.toString();
    servings.text = x.servings.toString();
    price.text = x.sellingPrice?.toString() ?? '';
    targetCtl.text = x.targetPct?.toString() ?? '';
    instructions.text = x.instructions;
    dirty = widget.draft != null;
    setState(() {});
  }

  void _sync() {
    final x = r!;
    x.name = name.text.trim();
    x.sizeLabel = size.text.trim();
    x.outputQty = M.tryParse(outQty.text) ?? Decimal.zero;
    x.servings = M.tryParse(servings.text) ?? Decimal.zero;
    x.sellingPrice = M.tryParse(price.text);
    x.targetPct = M.tryParse(targetCtl.text);
    x.instructions = instructions.text;
  }

  void _changed() => setState(() {
    dirty = true;
    _sync();
  });

  @override
  Widget build(BuildContext context) {
    if (r == null || e == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final x = r!;
    final c = e!.costOf(x);
    final a = c.analysis;
    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await confirm(context, 'Unsaved changes', 'Leave without saving?', yes: 'Leave');
        if (leave && context.mounted) {
          setState(() => dirty = false);
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(x.id == null ? t('New Recipe') : t('Recipe Costing')),
          actions: [
            if (x.id != null)
              PopupMenuButton<String>(
                onSelected: _menu,
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'variation', child: Text(t('Variation'))),
                  PopupMenuItem(value: 'delete', child: Text(t('Delete'))),
                ],
              ),
          ],
        ),
        body: Column(
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(14, 4, 14, 8), child: _headerCard(x, c)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.line),
                ),
                child: TabBar(
                  controller: tabs,
                  labelPadding: EdgeInsets.zero,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                  tabs: [
                    Tab(text: t('Ingredients')),
                    Tab(text: t('Details')),
                    Tab(text: t('Packaging')),
                    Tab(text: t('Analysis')),
                  ],
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: tabs,
                children: [_ingredientsTab(x, c), _detailsTab(x), _packagingTab(x, c), _analysisTab(x, c, a)],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: x.id == null ? null : () => _duplicate(false),
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: Text(t('Duplicate')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _share(x, c),
                        icon: const Icon(Icons.share_outlined, size: 18),
                        label: Text(t('Share')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: saving ? null : _save,
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: Text(t('Save Recipe')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerCard(Recipe x, RecipeCost c) {
    final cat = cats.where((k) => k.id == x.categoryId).map((k) => k.name).firstOrNull;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            GestureDetector(
              onTap: () async {
                final p = await pickImage(context);
                if (p != null) {
                  x.imagePath = p;
                  _changed();
                }
              },
              child: ItemThumb(x.imagePath, fallback: Icons.add_a_photo_outlined, size: 70),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    x.name.isEmpty ? 'Untitled recipe' : x.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (x.sizeLabel.isNotEmpty) Pill(x.sizeLabel),
                      if (cat != null) Pill(cat, color: ZColors.blue),
                      if (x.isSubRecipe) const Pill('Sub-recipe', color: ZColors.purple),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Yield: ${M.num(x.outputQty)} ${Units.short(x.outputUnit)} • ${M.num(x.servings)} serving(s)',
                    style: TextStyle(fontSize: 12, color: context.dim),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ ingredients
  Widget _ingredientsTab(Recipe x, RecipeCost c) {
    final a = c.analysis;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
      children: [
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                color: context.isDark ? ZColors.navy2 : const Color(0xFFF0F3F9),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                child: const Row(
                  children: [
                    SizedBox(
                      width: 22,
                      child: Text('#', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    Expanded(
                      flex: 5,
                      child: Text('Ingredient', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'Qty',
                        textAlign: TextAlign.end,
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: Text(
                        'Cost (PKR)',
                        textAlign: TextAlign.end,
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
              if (c.lines.isEmpty) const EmptyState(icon: Icons.playlist_add, text: 'Add ingredients or sub-recipes like Pizza Sauce.'),
              for (var k = 0; k < c.lines.length; k++) _lineRow(k, c.lines[k], x),
              InkWell(
                onTap: () => _addItem(x),
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_circle_outline, color: ZColors.orange),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Add ingredient / sub-recipe',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: ZColors.orange, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF8A4310), Color(0xFF5B2E0E)])),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        t('Total Food Cost'),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ),
                    Text(
                      '${M.rs(c.foodCost)}${c.complete ? '' : ' *'}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (!c.complete) ...[WarningBox(c.warnings, title: '* Cost is incomplete'), const SizedBox(height: 10)],
        if (!x.isSubRecipe) ...[
          Row(
            children: [
              Expanded(
                child: _miniCard(
                  Icons.sell_outlined,
                  t('Selling Price'),
                  M.rs(x.sellingPrice),
                  ZColors.orange,
                  onTap: () {
                    tabs.animateTo(1);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _miniCard(Icons.restaurant, t('Food Cost %'), M.percent(a.foodCostPct), pctColor(a.foodCostPct, a.targetPct)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _grossCard(a),
        ] else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  KV('Makes', '${M.num(x.outputQty)} ${Units.short(x.outputUnit)}'),
                  KV('Food cost per ${Units.short(c.outputBaseUnit)}', M.unitRs(c.foodCostPerBase), bold: true, color: ZColors.orange),
                  if (c.outputBaseUnit != 'pc')
                    KV(
                      'Food cost per ${c.outputBaseUnit == 'g' ? 'KG' : 'Litre'}',
                      M.rs(c.foodCostPerBase == null ? null : c.foodCostPerBase! * Decimal.fromInt(1000)),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _lineRow(int k, LineCost l, Recipe x) {
    return InkWell(
      onTap: () => _editItem(x, k),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.line)),
        ),
        child: Row(
          children: [
            SizedBox(width: 22, child: Text('${k + 1}')),
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (l.type == 'recipe')
                        const Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: Icon(Icons.subdirectory_arrow_right, size: 14, color: ZColors.purple),
                        ),
                      Flexible(
                        child: Text(
                          l.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    l.unitCost == null ? (l.warning ?? '') : '${M.unitRs(l.unitCost)}/${Units.short(l.baseUnit)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: l.warning != null ? ZColors.amber : context.dim),
                  ),
                ],
              ),
            ),
            Expanded(flex: 3, child: Text('${M.num(l.qty)} ${Units.short(l.unit)}', textAlign: TextAlign.end)),
            Expanded(
              flex: 4,
              child: Text(
                l.cost == null ? '—' : M.rs(l.cost),
                textAlign: TextAlign.end,
                style: TextStyle(fontWeight: FontWeight.w700, color: l.cost == null ? ZColors.amber : null),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniCard(IconData i, String label, String value, Color color, {VoidCallback? onTap}) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(i, color: color, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 12, color: context.dim)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      value,
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: color),
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null) Icon(Icons.edit_outlined, size: 16, color: context.dim),
          ],
        ),
      ),
    ),
  );

  Widget _grossCard(FoodCostAnalysis a) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      color: ZColors.green.withValues(alpha: context.isDark ? 0.16 : 0.08),
      border: Border.all(color: ZColors.green.withValues(alpha: 0.6)),
    ),
    child: Row(
      children: [
        const Icon(Icons.savings_outlined, color: ZColors.amber, size: 32),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('Gross Contribution'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              Text('(Selling Price − Total Direct Cost)', style: TextStyle(fontSize: 11.5, color: context.dim)),
            ],
          ),
        ),
        Text(M.rs(a.grossContribution), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
      ],
    ),
  );

  Future<void> _addItem(Recipe x) async {
    final it = await pickItem(context, e!, forRecipeId: x.id);
    if (it == null || !mounted) return;
    final res = await _qtyDialog(it, isNew: true);
    if (res == null) return;
    x.items.add(res);
    _changed();
  }

  Future<void> _editItem(Recipe x, int k) async {
    final res = await _qtyDialog(x.items[k], isNew: false);
    if (res == null) return;
    if (res.type == 'delete') {
      x.items.removeAt(k);
    } else {
      x.items[k] = res;
    }
    _changed();
  }

  /// Asks quantity + unit for an item. Returns type 'delete' to remove.
  Future<RecipeItem?> _qtyDialog(RecipeItem it, {required bool isNew}) async {
    final isIng = it.type == 'ingredient';
    final ing = isIng ? e!.ingredients[it.refId] : null;
    final sub = isIng ? null : e!.recipes[it.refId];
    final base = isIng ? (ing?.baseUnit ?? 'g') : (sub == null ? 'g' : CostEngine.outputBaseUnitOf(sub));
    final units = Units.usableUnits(base, ing?.conversions ?? {});
    var unit = units.contains(it.unit) ? it.unit : base;
    final q = TextEditingController(text: isNew ? '' : it.qty.toString());
    return showDialog<RecipeItem>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(ing?.name ?? sub?.name ?? 'Item'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: q,
                      autofocus: true,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Quantity (usable)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 110,
                    child: DropdownButtonFormField<String>(
                      initialValue: unit,
                      items: [for (final u in units) DropdownMenuItem(value: u, child: Text(Units.label(u)))],
                      onChanged: (v) => set(() => unit = v!),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            if (!isNew)
              TextButton(
                onPressed: () => Navigator.pop(c, RecipeItem(type: 'delete', refId: 0, qty: Decimal.zero, unit: '')),
                child: Text(t('Delete'), style: const TextStyle(color: ZColors.red)),
              ),
            TextButton(onPressed: () => Navigator.pop(c), child: Text(t('Cancel'))),
            FilledButton(
              onPressed: () {
                final v = M.tryParse(q.text);
                if (v == null || v <= Decimal.zero) {
                  toast(c, 'Enter a quantity more than zero', error: true);
                  return;
                }
                Navigator.pop(c, RecipeItem(type: it.type, refId: it.refId, qty: v, unit: unit));
              },
              child: Text(t('OK')),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ details
  Widget _detailsTab(Recipe x) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      children: [
        TextField(
          controller: name,
          onChanged: (_) => _changed(),
          decoration: InputDecoration(labelText: '${t('Name')} *'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int?>(
                initialValue: cats.any((k) => k.id == x.categoryId) ? x.categoryId : null,
                decoration: InputDecoration(labelText: t('Category')),
                items: [
                  const DropdownMenuItem(value: null, child: Text('—')),
                  for (final k in cats) DropdownMenuItem(value: k.id, child: Text(k.name)),
                ],
                onChanged: (v) {
                  x.categoryId = v;
                  _changed();
                },
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () async {
                final n = await askText(context, 'New category');
                if (n == null || !mounted) return;
                final s = context.read<AppState>();
                final id = await s.repo.addCategory(s.bid, 'recipe', n);
                cats = await s.repo.categories(s.bid, 'recipe');
                x.categoryId = id;
                _changed();
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: size,
          onChanged: (_) => _changed(),
          decoration: const InputDecoration(labelText: 'Size (e.g. Medium 10 inch, Regular)'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: outQty,
                onChanged: (_) => _changed(),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: '${t('Output quantity')} (one batch)'),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 120,
              child: DropdownButtonFormField<String>(
                initialValue: x.outputUnit,
                decoration: const InputDecoration(labelText: 'Unit'),
                items: [
                  for (final u in ['pc', 'kg', 'g', 'l', 'ml', 'dozen']) DropdownMenuItem(value: u, child: Text(Units.label(u))),
                ],
                onChanged: (v) {
                  x.outputUnit = v!;
                  _changed();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: servings,
          onChanged: (_) => _changed(),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: '${t('Servings')} per batch'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: price,
          onChanged: (_) => _changed(),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: '${t('Selling Price')} (Rs.) per batch', helperText: 'Leave empty for sub-recipes'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: targetCtl,
          onChanged: (_) => _changed(),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: t('Target Food Cost %'), hintText: 'Default ${M.num(target)}%', suffixText: '%'),
        ),
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: x.isSubRecipe,
          title: const Text('Sub-recipe (used inside other recipes)'),
          subtitle: const Text('e.g. Pizza Sauce, Dough, Garlic Mayo'),
          onChanged: (v) {
            x.isSubRecipe = v;
            _changed();
          },
        ),
        const SizedBox(height: 6),
        TextField(
          controller: instructions,
          onChanged: (_) => _changed(),
          maxLines: 6,
          decoration: InputDecoration(labelText: t('Preparation instructions'), alignLabelWithHint: true),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ packaging & other costs
  Widget _packagingTab(Recipe x, RecipeCost c) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      children: [
        SectionTitle(
          t('Packaging'),
          trailing: TextButton.icon(onPressed: () => _addPack(x), icon: const Icon(Icons.add), label: Text(t('Add'))),
        ),
        if (c.packLines.isEmpty)
          Text('No packaging. Add a pizza box, tissue, sauce cup…', style: TextStyle(color: context.dim))
        else
          Card(
            child: Column(
              children: [
                for (var k = 0; k < c.packLines.length; k++)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.takeout_dining_outlined, color: ZColors.orange),
                    title: Text(c.packLines[k].name),
                    subtitle: Text(c.packLines[k].warning ?? '${M.num(c.packLines[k].qty)} × ${M.rs(c.packLines[k].unitCost)}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(M.rs(c.packLines[k].cost), style: const TextStyle(fontWeight: FontWeight.w700)),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            x.packs.removeAt(k);
                            _changed();
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        SectionTitle(
          t('Other Direct Costs'),
          trailing: TextButton.icon(onPressed: () => _addExtra(x), icon: const Icon(Icons.add), label: Text(t('Add'))),
        ),
        Text(
          'Optional: direct labour, electricity, gas, other production overheads (per batch).',
          style: TextStyle(color: context.dim, fontSize: 12),
        ),
        const SizedBox(height: 6),
        if (c.extraLines.isNotEmpty)
          Card(
            child: Column(
              children: [
                for (var k = 0; k < x.extras.length; k++)
                  ListTile(
                    dense: true,
                    leading: Icon(_extraIcon(x.extras[k].kind), color: ZColors.orange),
                    title: Text(x.extras[k].label.isEmpty ? _extraName(x.extras[k].kind) : x.extras[k].label),
                    subtitle: Text(_extraName(x.extras[k].kind)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(M.rs(x.extras[k].amount), style: const TextStyle(fontWeight: FontWeight.w700)),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            x.extras.removeAt(k);
                            _changed();
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                KV(t('Total Food Cost'), M.rs(c.foodCost)),
                KV(t('Packaging Cost'), M.rs(c.packagingCost)),
                KV(t('Other Direct Costs'), M.rs(c.otherCost)),
                const Divider(),
                KV(t('Total Direct Cost'), M.rs(c.totalDirect), bold: true, color: ZColors.orange),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String _extraName(String k) =>
      const {
        'labour': 'Direct labour',
        'electricity': 'Electricity',
        'gas': 'Gas',
        'overhead': 'Production overhead',
        'other': 'Other direct cost',
      }[k] ??
      k;

  static IconData _extraIcon(String k) => switch (k) {
    'labour' => Icons.person_outline,
    'electricity' => Icons.bolt_outlined,
    'gas' => Icons.local_fire_department_outlined,
    _ => Icons.receipt_outlined,
  };

  Future<void> _addPack(Recipe x) async {
    final list = e!.packaging.values.toList()..sort((a, b) => a.name.compareTo(b.name));
    if (list.isEmpty) {
      toast(context, 'Add packaging items first (menu → Packaging)', error: true);
      return;
    }
    final p = await showModalBottomSheet<Packaging>(
      context: context,
      builder: (c) => ListView(
        children: [
          for (final p in list)
            ListTile(
              leading: const Icon(Icons.takeout_dining_outlined),
              title: Text(p.name),
              subtitle: Text(p.unitCost == null ? 'Price missing' : '${M.rs(p.unitCost)} each'),
              onTap: () => Navigator.pop(c, p),
            ),
        ],
      ),
    );
    if (p == null || !mounted) return;
    final q = await askText(context, 'How many ${p.name}?', initial: '1', label: 'Quantity');
    final v = M.tryParse(q);
    if (v == null || v <= Decimal.zero) return;
    x.packs.add(RecipePack(packagingId: p.id!, qty: v));
    _changed();
  }

  Future<void> _addExtra(Recipe x) async {
    var kind = 'labour';
    final label = TextEditingController();
    final amount = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(t('Other Direct Costs')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: kind,
                items: [
                  for (final k in ['labour', 'electricity', 'gas', 'overhead', 'other'])
                    DropdownMenuItem(value: k, child: Text(_extraName(k))),
                ],
                onChanged: (v) => set(() => kind = v!),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: label,
                decoration: const InputDecoration(labelText: 'Label (optional)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount (Rs.) per batch'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t('Add'))),
          ],
        ),
      ),
    );
    final v = M.tryParse(amount.text);
    if (ok != true || v == null || v < Decimal.zero) return;
    x.extras.add(RecipeExtra(kind: kind, label: label.text.trim(), amount: v));
    _changed();
  }

  // ------------------------------------------------------------ analysis
  Widget _analysisTab(Recipe x, RecipeCost c, FoodCostAnalysis a) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      children: [
        if (!c.complete) ...[WarningBox(c.warnings), const SizedBox(height: 10)],
        if (a.overTarget)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: ZColors.red.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ZColors.red.withValues(alpha: 0.6)),
            ),
            child: Row(
              children: [
                const Icon(Icons.trending_up, color: ZColors.red),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Food cost ${M.percent(a.foodCostPct)} is above target ${M.percent(a.targetPct)}. '
                    'Suggested price ${M.rs(a.suggestedPrice)}.',
                  ),
                ),
              ],
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                KV('Food Cost (ingredients)', M.rs(c.foodCost), bold: true),
                KV(t('Packaging Cost'), M.rs(c.packagingCost)),
                KV(t('Other Direct Costs'), M.rs(c.otherCost)),
                KV(t('Total Direct Cost'), M.rs(c.totalDirect), bold: true),
                const Divider(),
                KV(t('Selling Price'), M.rs(a.sellingPrice)),
                KV(t('Food Cost %'), M.percent(a.foodCostPct), bold: true, color: pctColor(a.foodCostPct, a.targetPct)),
                KV('Total direct cost %', M.percent(a.totalCostPct)),
                KV('Target food cost', '${M.percent(a.targetPct)}  (${M.rs(a.targetFoodCost)})'),
                KV(
                  'Cost difference vs target',
                  M.rs(a.costDifference),
                  color: a.costDifference == null ? null : (a.costDifference! > Decimal.zero ? ZColors.red : ZColors.green),
                ),
                KV(t('Suggested Selling Price'), M.rs(a.suggestedPrice), bold: true, color: ZColors.orange),
                KV(t('Gross Contribution'), M.rs(a.grossContribution), bold: true, color: ZColors.green),
                const Divider(),
                KV(t('Cost per serving'), M.rs(c.costPerServing)),
                KV('Food cost per serving', M.rs(c.foodCostPerServing)),
                KV('Food cost per ${Units.short(c.outputBaseUnit)}', M.unitRs(c.foodCostPerBase)),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Gross contribution is not net profit: rent, salaries and other running costs are not included.',
            style: TextStyle(fontSize: 11.5, color: context.dim),
          ),
        ),
        if (history.isNotEmpty) ...[
          SectionTitle('Cost history (saved snapshots)'),
          Card(
            child: Column(
              children: [
                for (final h in history.take(20))
                  ListTile(
                    dense: true,
                    title: Text('${M.rs(h.foodCost)} food • ${M.rs(h.totalCost)} total'),
                    subtitle: Text('${fmtDateTime(h.at)} • ${h.reason}'),
                    trailing: Text(M.percent(h.foodCostPct)),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ------------------------------------------------------------ actions
  Future<void> _save() async {
    _sync();
    final x = r!;
    if (x.name.isEmpty) {
      tabs.animateTo(1);
      toast(context, 'Enter a recipe name', error: true);
      return;
    }
    if (x.outputQty <= Decimal.zero || x.servings <= Decimal.zero) {
      tabs.animateTo(1);
      toast(context, 'Output quantity and servings must be more than zero', error: true);
      return;
    }
    if (x.targetPct != null && (x.targetPct! <= Decimal.zero || x.targetPct! >= M.hundred)) {
      toast(context, 'Target % must be between 1 and 99', error: true);
      return;
    }
    setState(() => saving = true);
    final s = context.read<AppState>();
    try {
      await s.repo.saveRecipe(x);
      s.changed();
      dirty = false;
      e = await s.repo.engine(s.bid);
      history = await s.repo.snapshots(s.bid, recipeId: x.id);
      if (mounted) toast(context, t('Saved'));
    } on ArgumentError catch (err) {
      if (mounted) toast(context, '${err.message}', error: true);
    } catch (err) {
      if (mounted) toast(context, 'Could not save: $err', error: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _duplicate(bool variation) async {
    if (dirty) {
      toast(context, 'Save the recipe first', error: true);
      return;
    }
    final n = await askText(
      context,
      variation ? 'Variation name' : 'Name of copy',
      initial: variation ? '${r!.name} - ' : '${r!.name} (copy)',
    );
    if (n == null || !mounted) return;
    final s = context.read<AppState>();
    final id = await s.repo.duplicateRecipe(r!, name: n, asVariation: variation);
    s.changed();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => RecipeEditorScreen(recipeId: id)));
  }

  Future<void> _menu(String v) async {
    if (v == 'variation') return _duplicate(true);
    if (v == 'delete') {
      final s = context.read<AppState>();
      final used = await s.repo.recipeUsedBy(s.bid, r!.id!);
      if (!mounted) return;
      final msg = used.isEmpty
          ? 'Delete ${r!.name}? Saved cost history stays in reports.'
          : '${r!.name} is used inside: ${used.join(', ')}. Those recipes will show a warning. Delete anyway?';
      if (!await confirm(context, t('Are you sure?'), msg, yes: t('Delete'), danger: true)) return;
      await s.repo.deleteRecipe(s.bid, r!.id!);
      s.changed();
      if (mounted) {
        dirty = false;
        Navigator.pop(context);
      }
    }
  }

  void _share(Recipe x, RecipeCost c) {
    final a = c.analysis;
    final b = StringBuffer()
      ..writeln('*${x.name}*${x.sizeLabel.isEmpty ? '' : ' (${x.sizeLabel})'}')
      ..writeln('Yield: ${M.num(x.outputQty)} ${Units.short(x.outputUnit)}');
    for (final l in c.lines) {
      b.writeln('• ${l.name}: ${M.num(l.qty)} ${Units.short(l.unit)} = ${M.rs(l.cost)}');
    }
    for (final l in c.packLines) {
      b.writeln('• ${l.name} × ${M.num(l.qty)} = ${M.rs(l.cost)}');
    }
    b
      ..writeln('Food cost: ${M.rs(c.foodCost)}')
      ..writeln('Total direct cost: ${M.rs(c.totalDirect)}')
      ..writeln('Selling price: ${M.rs(a.sellingPrice)}')
      ..writeln('Food cost %: ${M.percent(a.foodCostPct)}')
      ..writeln('Gross contribution: ${M.rs(a.grossContribution)}');
    if (!c.complete) b.writeln('(Some costs are missing)');
    b.writeln('\nZahi Food Coster • Zahi Tech 0301-8820444');
    SharePlus.instance.share(ShareParams(text: b.toString(), subject: x.name));
  }
}
