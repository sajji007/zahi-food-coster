import 'package:decimal/decimal.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/money.dart';
import '../../core/quick_cost.dart';
import '../../l10n/strings.dart';
import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/loader.dart';

/// Saved quick cost sheets of the active business.
class QuickCostListScreen extends StatefulWidget {
  const QuickCostListScreen({super.key});
  @override
  State<QuickCostListScreen> createState() => _QuickCostListScreenState();
}

class _QuickCostListScreenState extends State<QuickCostListScreen> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    void open(QuickCost? q) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => QuickCostEditorScreen(sheet: q)));
    return Scaffold(
      appBar: AppBar(title: Text(t('Quick Cost Calculator'))),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: ZColors.orange,
        onPressed: () => open(null),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text(
          t('New calculation'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: Loader<List<QuickCost>>(
        load: (s) => s.repo.quickCosts(s.bid),
        builder: (context, all) {
          final ql = q.toLowerCase();
          final list = all.where((x) => ql.isEmpty || x.name.toLowerCase().contains(ql)).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 100),
            children: [
              PageHeader(
                icon: Icons.calculate_outlined,
                title: t('Quick Cost Calculator'),
                subtitle: t('Item name, prices, instant food cost'),
              ),
              const SizedBox(height: 12),
              if (all.isNotEmpty) ...[
                Text(t('Saved costs'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                TextField(
                  onChanged: (v) => setState(() => q = v),
                  decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: t('Search')),
                ),
                const SizedBox(height: 10),
              ],
              if (all.isNotEmpty && list.isEmpty) Text('No saved cost matches.', style: TextStyle(color: context.dim)),
              if (all.isEmpty)
                EmptyState(
                  icon: Icons.calculate_outlined,
                  text: 'Write the item name, then each ingredient with its price. The total food cost shows at once.',
                  action: FilledButton.icon(onPressed: () => open(null), icon: const Icon(Icons.add), label: Text(t('New calculation'))),
                ),
              for (final x in list) ...[
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.receipt_outlined, color: ZColors.orange),
                    title: Text(x.name.isEmpty ? '(no name)' : x.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(
                      '${x.priced.length} items${x.updatedAt == null ? '' : ' • ${fmtDate(x.updatedAt!)}'}'
                      '${x.missing.isEmpty ? '' : ' • ${x.missing.length} price missing'}',
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(M.rs(x.total), style: const TextStyle(fontWeight: FontWeight.w800)),
                        if (x.sellingPrice != null)
                          Text('Food ${M.percent(x.analysis(null).foodCostPct)}', style: TextStyle(fontSize: 11.5, color: context.dim)),
                      ],
                    ),
                    onTap: () => open(x),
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
}

class _Row {
  final TextEditingController name;
  final TextEditingController amount;
  final FocusNode nameFocus = FocusNode();
  final FocusNode amountFocus = FocusNode();
  _Row([String n = '', String a = '']) : name = TextEditingController(text: n), amount = TextEditingController(text: a);
  void dispose() {
    name.dispose();
    amount.dispose();
    nameFocus.dispose();
    amountFocus.dispose();
  }
}

class QuickCostEditorScreen extends StatefulWidget {
  final QuickCost? sheet;
  const QuickCostEditorScreen({super.key, this.sheet});
  @override
  State<QuickCostEditorScreen> createState() => _QuickCostEditorScreenState();
}

class _QuickCostEditorScreenState extends State<QuickCostEditorScreen> {
  final name = TextEditingController();
  final price = TextEditingController();
  final rows = <_Row>[];
  int? id;
  Decimal? target;
  bool dirty = false;

  @override
  void initState() {
    super.initState();
    final q = widget.sheet;
    if (q != null) {
      id = q.id;
      name.text = q.name;
      price.text = q.sellingPrice?.toString() ?? '';
      for (final l in q.lines) {
        rows.add(_Row(l.name, l.amount?.toString() ?? ''));
      }
    }
    while (rows.length < 2) {
      rows.add(_Row());
    }
    final s = context.read<AppState>();
    s.repo.targetPct(s.bid).then((v) {
      if (mounted) setState(() => target = v);
    });
  }

  @override
  void dispose() {
    for (final r in rows) {
      r.dispose();
    }
    name.dispose();
    price.dispose();
    super.dispose();
  }

  QuickCost _sheet() => QuickCost(
    id: id,
    businessId: context.read<AppState>().bid,
    name: name.text.trim(),
    sellingPrice: M.tryParse(price.text),
    lines: [for (final r in rows) QuickLine(name: r.name.text.trim(), amount: M.tryParse(r.amount.text))],
  );

  void _addRow({bool focus = true}) {
    final r = _Row();
    setState(() => rows.add(r));
    if (focus) WidgetsBinding.instance.addPostFrameCallback((_) => r.nameFocus.requestFocus());
  }

  void _changed() => setState(() => dirty = true);

  @override
  Widget build(BuildContext context) {
    final q = _sheet();
    final a = q.analysis(target);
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
          title: Text(t('Quick Cost Calculator'), style: const TextStyle(fontSize: 17)),
          actions: [
            if (id != null)
              IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: t('Delete'),
                onPressed: () async {
                  if (!await confirm(context, t('Are you sure?'), 'Delete this calculation?', danger: true, yes: t('Delete'))) return;
                  if (!context.mounted) return;
                  final s = context.read<AppState>();
                  await s.repo.deleteQuickCost(s.bid, id!);
                  s.changed();
                  if (context.mounted) {
                    dirty = false;
                    Navigator.pop(context);
                  }
                },
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
          children: [
            TextField(
              key: const Key('qc_name'),
              controller: name,
              onChanged: (_) => _changed(),
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                labelText: t('Item name'),
                hintText: 'e.g. Zinger Burger',
                prefixIcon: const Icon(Icons.fastfood_outlined),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Container(
                    color: context.isDark ? ZColors.navy2 : const Color(0xFFF0F3F9),
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 24,
                          child: Text('#', style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        Expanded(
                          flex: 5,
                          child: Text(t('Ingredient'), style: const TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            t('Price (Rs.)'),
                            textAlign: TextAlign.end,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 36),
                      ],
                    ),
                  ),
                  for (var k = 0; k < rows.length; k++) _row(k),
                  InkWell(
                    onTap: _addRow,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.add_circle_outline, color: ZColors.orange),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              t('Add row'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: ZColors.orange, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
                          M.rs(q.total),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (q.missing.isNotEmpty || q.hasNegative) ...[
              const SizedBox(height: 10),
              WarningBox([
                for (final l in q.missing) '${l.name}: price not written, not counted in total',
                if (q.hasNegative) 'A price is negative, please check',
              ]),
            ],
            const SizedBox(height: 12),
            TextField(
              key: const Key('qc_price'),
              controller: price,
              onChanged: (_) => _changed(),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              decoration: InputDecoration(
                labelText: '${t('Selling Price')} (Rs.) — ${t('optional')}',
                prefixIcon: const Icon(Icons.sell_outlined),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    KV(t('Total Food Cost'), M.rs(q.total), bold: true),
                    KV(t('Food Cost %'), M.percent(a.foodCostPct), bold: true, color: pctColor(a.foodCostPct, a.targetPct)),
                    KV(t('Gross Contribution'), M.rs(a.grossContribution), color: ZColors.green),
                    KV('${t('Suggested Selling Price')} (${M.percent(a.targetPct)})', M.rs(a.suggestedPrice), color: ZColors.orange),
                    if (a.overTarget)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Food cost is above your target ${M.percent(a.targetPct)}',
                          style: const TextStyle(color: ZColors.red, fontWeight: FontWeight.w700),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _share(q, a.foodCostPct),
                    icon: const Icon(Icons.share_outlined, size: 18),
                    label: Text(t('Share')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(onPressed: _clear, icon: const Icon(Icons.restart_alt, size: 18), label: Text(t('Clear'))),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save_outlined, size: 18), label: Text(t('Save'))),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(int k) {
    final r = rows[k];
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.line)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Text('${k + 1}', style: TextStyle(color: context.dim)),
          ),
          Expanded(
            flex: 5,
            child: TextField(
              key: Key('qc_row_name_$k'),
              controller: r.name,
              focusNode: r.nameFocus,
              onChanged: (_) => _changed(),
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => r.amountFocus.requestFocus(),
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'e.g. Chicken',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                filled: false,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: TextField(
              key: Key('qc_row_amt_$k'),
              controller: r.amount,
              focusNode: r.amountFocus,
              onChanged: (_) => _changed(),
              textAlign: TextAlign.end,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              textInputAction: TextInputAction.next,
              onSubmitted: (_) {
                if (k == rows.length - 1) {
                  _addRow();
                } else {
                  rows[k + 1].nameFocus.requestFocus();
                }
              },
              decoration: const InputDecoration(hintText: '0', border: InputBorder.none, enabledBorder: InputBorder.none, filled: false),
            ),
          ),
          SizedBox(
            width: 36,
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: Icon(Icons.close, size: 18, color: context.dim),
              onPressed: () {
                setState(() {
                  rows.removeAt(k).dispose();
                  if (rows.isEmpty) rows.add(_Row());
                  dirty = true;
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final q = _sheet();
    if (q.name.isEmpty) {
      toast(context, 'Write the item name first', error: true);
      return;
    }
    if (q.priced.isEmpty) {
      toast(context, 'Write at least one price', error: true);
      return;
    }
    if (q.hasNegative) {
      toast(context, 'A price is negative, please check', error: true);
      return;
    }
    final s = context.read<AppState>();
    id = await s.repo.saveQuickCost(q);
    s.changed();
    if (!mounted) return;
    setState(() => dirty = false);
    toast(context, '${t('Saved')}: ${q.name} = ${M.rs(q.total)}');
  }

  Future<void> _clear() async {
    if (dirty && !await confirm(context, t('Clear'), 'Clear all rows and start a new calculation?')) return;
    setState(() {
      for (final r in rows) {
        r.dispose();
      }
      rows
        ..clear()
        ..addAll([_Row(), _Row()]);
      name.clear();
      price.clear();
      id = null;
      dirty = false;
    });
  }

  void _share(QuickCost q, Decimal? pct) {
    final b = StringBuffer('*${q.name.isEmpty ? 'Cost' : q.name}*\n');
    for (final l in q.lines) {
      if (l.name.isEmpty && l.amount == null) continue;
      b.writeln('• ${l.name.isEmpty ? '-' : l.name}: ${l.amount == null ? '(no price)' : M.rs(l.amount)}');
    }
    b.writeln('Total food cost: ${M.rs(q.total)}');
    if (q.sellingPrice != null) {
      b
        ..writeln('Selling price: ${M.rs(q.sellingPrice)}')
        ..writeln('Food cost %: ${M.percent(pct)}');
    }
    b.writeln('\nZahi Food Coster • Zahi Tech 0301-8820444');
    SharePlus.instance.share(ShareParams(text: b.toString(), subject: q.name));
  }
}
