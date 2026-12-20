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

class IngredientEditScreen extends StatefulWidget {
  final int? ingredientId;
  const IngredientEditScreen({super.key, this.ingredientId});
  @override
  State<IngredientEditScreen> createState() => _IngredientEditScreenState();
}

class _IngredientEditScreenState extends State<IngredientEditScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final brand = TextEditingController();
  final supplier = TextEditingController();
  final qty = TextEditingController();
  final price = TextEditingController();
  final usable = TextEditingController();
  final notes = TextEditingController();
  Ingredient? ing;
  List<Category> cats = [];
  List<Purchase> history = [];
  bool loading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = context.read<AppState>();
    cats = await s.repo.categories(s.bid, 'ingredient');
    if (widget.ingredientId != null) {
      ing = await s.repo.ingredient(s.bid, widget.ingredientId!);
      history = await s.repo.purchases(s.bid, ingredientId: widget.ingredientId);
    }
    ing ??= Ingredient(businessId: s.bid, name: '', purchaseDate: DateTime.now());
    final i = ing!;
    name.text = i.name;
    brand.text = i.brand;
    supplier.text = i.supplier;
    qty.text = i.purchaseQty?.toString() ?? '';
    price.text = i.purchasePrice?.toString() ?? '';
    usable.text = i.usableQty?.toString() ?? '';
    notes.text = i.notes;
    setState(() => loading = false);
  }

  /// Copy of the form as an Ingredient for live calculation.
  Ingredient _current() => ing!.copy()
    ..name = name.text.trim()
    ..brand = brand.text.trim()
    ..supplier = supplier.text.trim()
    ..purchaseQty = M.tryParse(qty.text)
    ..purchasePrice = M.tryParse(price.text)
    ..usableQty = M.tryParse(usable.text)
    ..notes = notes.text.trim();

  void _setUnit(String u) {
    final i = ing!;
    i.purchaseUnit = u;
    final d = Units.dimOf(u);
    if (d != null) i.baseUnit = Units.baseOf(d);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final i = ing!;
    final cur = _current();
    final c = CostEngine.ingredientCostOf(cur);
    final units = [...Units.allCodes, ...i.conversions.keys.where((k) => !Units.allCodes.contains(k))];
    final needsConv = Units.dimOf(i.purchaseUnit) == null && !i.conversions.containsKey(i.purchaseUnit);
    return Scaffold(
      appBar: AppBar(
        title: Text(i.id == null ? t('Add Ingredient') : t('Edit')),
        actions: [if (i.id != null) IconButton(icon: const Icon(Icons.delete_outline), tooltip: t('Delete'), onPressed: _delete)],
      ),
      body: Form(
        key: form,
        onChanged: () => setState(() {}),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 30),
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: () async {
                    final p = await pickImage(context);
                    if (p != null) setState(() => i.imagePath = p);
                  },
                  child: Stack(children: [ItemThumb(i.imagePath, fallback: Icons.add_a_photo_outlined, size: 76)]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: name,
                    decoration: InputDecoration(labelText: '${t('Name')} *'),
                    validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: cats.any((x) => x.id == i.categoryId) ? i.categoryId : null,
                    decoration: InputDecoration(labelText: t('Category')),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('—')),
                      for (final x in cats) DropdownMenuItem(value: x.id, child: Text(x.name)),
                    ],
                    onChanged: (v) => i.categoryId = v,
                  ),
                ),
                IconButton(
                  tooltip: 'New category',
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: () async {
                    final s = context.read<AppState>();
                    final n = await askText(context, 'New category');
                    if (n == null || !mounted) return;
                    final id = await s.repo.addCategory(s.bid, 'ingredient', n);
                    cats = await s.repo.categories(s.bid, 'ingredient');
                    setState(() => i.categoryId = id);
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: brand,
                    decoration: InputDecoration(labelText: t('Brand')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: supplier,
                    decoration: InputDecoration(labelText: t('Supplier')),
                  ),
                ),
              ],
            ),
            SectionTitle('Purchase'),
            Row(
              children: [
                Expanded(
                  child: NumField(controller: qty, label: '${t('Purchase quantity')} *', required: true, allowZero: false),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 130,
                  child: DropdownButtonFormField<String>(
                    initialValue: i.purchaseUnit,
                    decoration: InputDecoration(labelText: t('Purchase unit')),
                    items: [for (final u in units) DropdownMenuItem(value: u, child: Text(Units.label(u)))],
                    onChanged: (v) => _setUnit(v!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            NumField(controller: price, label: '${t('Purchase Price')} (Rs.) *', required: true),
            const SizedBox(height: 10),
            NumField(controller: usable, label: '${t('Usable quantity')} (${Units.label(i.purchaseUnit)}) — after cleaning / bones'),
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4),
              child: Text(
                'Leave empty if all of it is usable. Recipes then use the real usable cost, so do not count waste again.',
                style: TextStyle(fontSize: 11.5, color: context.dim),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text('${t('Purchase date')}: ${i.purchaseDate == null ? '—' : fmtDate(i.purchaseDate!)}'),
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: i.purchaseDate ?? DateTime.now(),
                  firstDate: DateTime(2015),
                  lastDate: DateTime(2100),
                );
                if (d != null) setState(() => i.purchaseDate = d);
              },
            ),
            SectionTitle('Costing unit & sizes'),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'g', label: Text('Weight (g)'), icon: Icon(Icons.scale_outlined, size: 18)),
                ButtonSegment(value: 'ml', label: Text('Liquid (ml)'), icon: Icon(Icons.water_drop_outlined, size: 18)),
                ButtonSegment(value: 'pc', label: Text('Piece'), icon: Icon(Icons.egg_outlined, size: 18)),
              ],
              selected: {i.baseUnit},
              onSelectionChanged: (v) => setState(() => i.baseUnit = v.first),
            ),
            const SizedBox(height: 8),
            if (needsConv)
              WarningBox([
                'Set how much one ${Units.label(i.purchaseUnit)} holds (in ${i.baseUnit}). Packets and boxes have no standard size.',
              ], title: 'Size needed'),
            for (final e in i.conversions.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.swap_horiz, color: ZColors.orange),
                title: Text('1 ${Units.label(e.key)} = ${M.num(e.value)} ${Units.short(i.baseUnit)}'),
                trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => i.conversions.remove(e.key))),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add unit size (packet, box, bottle, custom)'),
                onPressed: () => _addConversion(i),
              ),
            ),
            SectionTitle('Cost (calculated)'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: c.ok
                    ? Column(
                        children: [
                          if (i.baseUnit == 'g') ...[
                            KV('Cost per KG', M.rs(c.costPerThousand), bold: true, color: ZColors.orange),
                            KV('Cost per Gram', M.unitRs(c.costPerBase)),
                          ] else if (i.baseUnit == 'ml') ...[
                            KV('Cost per Litre', M.rs(c.costPerThousand), bold: true, color: ZColors.orange),
                            KV('Cost per ML', M.unitRs(c.costPerBase)),
                          ] else
                            KV('Cost per Piece', M.unitRs(c.costPerBase), bold: true, color: ZColors.orange),
                          for (final e in i.conversions.entries) KV('Cost per ${Units.label(e.key)}', M.rs(c.costPerBase! * e.value)),
                          const Divider(),
                          KV(t('Waste'), '${M.num(c.wasteQty)} ${Units.short(i.purchaseUnit)} (${M.percent(c.wastePct)})'),
                          KV(t('Yield'), M.percent(c.yieldPct)),
                          KV(t('Previous price'), M.rs(i.previousPrice)),
                          KV(t('Current price'), M.rs(cur.purchasePrice)),
                          if (i.previousPrice != null && cur.purchasePrice != null)
                            KV(
                              'Difference',
                              M.rs(cur.purchasePrice! - i.previousPrice!),
                              color: cur.purchasePrice! > i.previousPrice! ? ZColors.red : ZColors.green,
                            ),
                        ],
                      )
                    : WarningBox([c.error ?? 'Enter purchase details']),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: notes,
              maxLines: 3,
              decoration: InputDecoration(labelText: t('Notes')),
            ),
            if (history.isNotEmpty) ...[
              SectionTitle(t('Price History')),
              Card(
                child: Column(
                  children: [
                    for (var k = 0; k < history.length; k++) _historyRow(history[k], k + 1 < history.length ? history[k + 1] : null),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(onPressed: saving ? null : _save, icon: const Icon(Icons.save_outlined), label: Text(t('Save'))),
          ],
        ),
      ),
    );
  }

  Widget _historyRow(Purchase p, Purchase? prev) {
    final diff = prev?.unitCost != null && p.unitCost != null ? p.unitCost! - prev!.unitCost! : null;
    final big = p.baseUnit == 'pc' ? '' : (p.baseUnit == 'g' ? '/kg' : '/L');
    final mult = p.baseUnit == 'pc' ? Decimal.one : Decimal.fromInt(1000);
    return ListTile(
      dense: true,
      title: Text('${M.rs(p.price)} for ${M.num(p.qty)} ${Units.short(p.unit)}'),
      subtitle: Text('${fmtDate(p.date)}${p.supplier.isEmpty ? '' : ' • ${p.supplier}'}'),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(p.unitCost == null ? '—' : '${M.rs(p.unitCost! * mult)}$big', style: const TextStyle(fontWeight: FontWeight.w700)),
          if (diff != null && diff != Decimal.zero)
            Text(
              '${diff > Decimal.zero ? '+' : ''}${M.rs(diff * mult)}',
              style: TextStyle(fontSize: 11, color: diff > Decimal.zero ? ZColors.red : ZColors.green),
            ),
        ],
      ),
    );
  }

  Future<void> _addConversion(Ingredient i) async {
    var unit = 'packet';
    final custom = TextEditingController();
    final factor = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Unit size'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: unit,
                decoration: const InputDecoration(labelText: 'Unit'),
                items: const [
                  DropdownMenuItem(value: 'packet', child: Text('Packet')),
                  DropdownMenuItem(value: 'box', child: Text('Box')),
                  DropdownMenuItem(value: 'bottle', child: Text('Bottle')),
                  DropdownMenuItem(value: 'pc', child: Text('Piece')),
                  DropdownMenuItem(value: 'custom', child: Text('Custom name…')),
                ],
                onChanged: (v) => set(() => unit = v!),
              ),
              if (unit == 'custom') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: custom,
                  decoration: const InputDecoration(labelText: 'Unit name (e.g. tin, tray, cup)'),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: factor,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'One of it holds', suffixText: i.baseUnit),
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
    if (ok != true) return;
    final f = M.tryParse(factor.text);
    final code = unit == 'custom' ? custom.text.trim().toLowerCase() : unit;
    if (f == null || f <= Decimal.zero || code.isEmpty) {
      if (mounted) toast(context, 'Enter a unit name and a size more than zero', error: true);
      return;
    }
    if (Units.dimOf(code) == Units.dimOfBase(i.baseUnit)) {
      if (mounted) toast(context, '${Units.label(code)} already converts automatically', error: true);
      return;
    }
    setState(() => i.conversions[code] = f);
  }

  Future<void> _save() async {
    if (!form.currentState!.validate()) return;
    final cur = _current();
    final c = CostEngine.ingredientCostOf(cur);
    if (!c.ok) {
      toast(context, c.error ?? 'Check the values', error: true);
      return;
    }
    setState(() => saving = true);
    final s = context.read<AppState>();
    try {
      await s.repo.saveIngredient(cur);
      s.changed();
      if (mounted) {
        toast(context, t('Saved'));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) toast(context, 'Could not save: $e', error: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _delete() async {
    final s = context.read<AppState>();
    final used = await s.repo.ingredientUsedBy(s.bid, ing!.id!);
    if (!mounted) return;
    final msg = used.isEmpty
        ? 'Delete ${ing!.name}? Its price history stays in reports.'
        : '${ing!.name} is used in: ${used.join(', ')}.\nThose recipes will show a missing ingredient warning. Delete anyway?';
    if (!await confirm(context, t('Are you sure?'), msg, yes: t('Delete'), danger: true)) return;
    await s.repo.deleteIngredient(s.bid, ing!.id!);
    s.changed();
    if (mounted) {
      toast(context, t('Deleted'));
      Navigator.pop(context);
    }
  }
}
