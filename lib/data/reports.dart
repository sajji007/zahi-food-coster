import 'package:decimal/decimal.dart';

import '../core/costing.dart';
import '../core/money.dart';
import '../core/units.dart';
import 'repo.dart';

class ReportFilter {
  final DateTime? from; // inclusive
  final DateTime? to; // exclusive
  final int? categoryId;
  final int? recipeId;
  final String label;
  const ReportFilter({this.from, this.to, this.categoryId, this.recipeId, this.label = 'All time'});
}

class ReportTable {
  final String title;
  final String subtitle;
  final List<String> columns;
  final Set<int> numeric;
  final List<List<String>> rows;
  final List<String> summary;
  final String? note;
  ReportTable({
    required this.title,
    required this.subtitle,
    required this.columns,
    this.numeric = const {},
    required this.rows,
    this.summary = const [],
    this.note,
  });
}

enum ReportKind {
  ingredientList('Ingredient List', 'Current ingredients, unit costs and yield'),
  purchaseHistory('Purchase Price History', 'Every purchase and price update'),
  recipeCost('Recipe Cost Report', 'Current cost of every recipe'),
  recipeHistory('Recipe Cost History', 'Saved cost snapshots (does not change later)'),
  pizzaCost('Pizza Cost Report', 'Each flavour and size'),
  batchRecipe('Batch Recipe Report', 'Sub-recipes and batches: cost per kg / g'),
  wastage('Wastage Report', 'Waste records and ingredient yields'),
  packagingCost('Packaging Cost Report', 'Packaging prices and use'),
  foodCostPct('Food Cost Percentage Report', 'Food cost % against target'),
  profitability('Profitability Analysis', 'Gross contribution by recipe'),
  priceImpact('Ingredient Price Impact Report', 'Price changes and affected recipes');

  final String title;
  final String desc;
  const ReportKind(this.title, this.desc);

  bool get usesDates => this == purchaseHistory || this == recipeHistory || this == wastage || this == priceImpact;
  bool get usesCategory =>
      this == ingredientList || this == recipeCost || this == foodCostPct || this == profitability || this == packagingCost;
  bool get usesRecipe => this == recipeCost || this == recipeHistory || this == foodCostPct || this == profitability;
}

String _d(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
String _rs(Decimal? v) => v == null ? '-' : M.rs(v).replaceFirst('Rs. ', '');
String _pct(Decimal? v) => v == null ? '-' : M.percent(v);

class Reports {
  static Future<ReportTable> build(Repo repo, int bid, ReportKind k, ReportFilter f) async {
    final cats = await repo.categoryNames(bid);
    switch (k) {
      case ReportKind.ingredientList:
        final ings = (await repo.ingredients(bid)).where((i) => f.categoryId == null || i.categoryId == f.categoryId).toList();
        return ReportTable(
          title: k.title,
          subtitle: k.desc,
          columns: ['Ingredient', 'Category', 'Purchase', 'Price (Rs)', 'Cost / KG,L,pc', 'Cost / g,ml', 'Yield', 'Supplier'],
          numeric: {3, 4, 5, 6},
          rows: [
            for (final i in ings)
              () {
                final c = CostEngine.ingredientCostOf(i);
                return [
                  i.name,
                  cats[i.categoryId] ?? '',
                  '${M.num(i.purchaseQty)} ${Units.short(i.purchaseUnit)}',
                  _rs(i.purchasePrice),
                  c.ok ? (i.baseUnit == 'pc' ? _rs(c.costPerBase) : _rs(c.costPerThousand)) : 'MISSING',
                  c.ok && i.baseUnit != 'pc' ? c.costPerBase!.round(scale: 4).toString() : '-',
                  _pct(c.yieldPct),
                  i.supplier,
                ];
              }(),
          ],
          summary: ['Ingredients: ${ings.length}', 'Missing prices: ${ings.where((i) => !CostEngine.ingredientCostOf(i).ok).length}'],
        );

      case ReportKind.purchaseHistory:
        final ps = await repo.purchases(bid, from: f.from, to: f.to);
        var total = Decimal.zero;
        for (final p in ps) {
          total += p.price ?? Decimal.zero;
        }
        return ReportTable(
          title: k.title,
          subtitle: '${k.desc} • ${f.label}',
          columns: ['Date', 'Ingredient', 'Qty', 'Price (Rs)', 'Usable', 'Unit cost', 'Supplier'],
          numeric: {3, 5},
          rows: [
            for (final p in ps)
              [
                _d(p.date),
                p.name,
                '${M.num(p.qty)} ${Units.short(p.unit)}',
                _rs(p.price),
                p.usableQty == null ? 'all' : M.num(p.usableQty),
                p.unitCost == null ? '-' : '${p.unitCost!.round(scale: 4)} /${Units.short(p.baseUnit)}',
                p.supplier,
              ],
          ],
          summary: ['Entries: ${ps.length}', 'Total purchase value: Rs. ${_rs(total)}'],
        );

      case ReportKind.recipeCost:
      case ReportKind.foodCostPct:
      case ReportKind.profitability:
        final e = await repo.engine(bid);
        var rs = e.recipes.values
            .where((r) => f.categoryId == null || r.categoryId == f.categoryId)
            .where((r) => f.recipeId == null || r.id == f.recipeId)
            .toList();
        if (k != ReportKind.recipeCost) {
          rs = rs.where((r) => r.sellingPrice != null && r.sellingPrice! > Decimal.zero).toList();
        }
        final costs = {for (final r in rs) r.id!: e.recipeCost(r.id!)};
        if (k == ReportKind.recipeCost) {
          rs.sort((a, b) => a.name.compareTo(b.name));
          var tf = Decimal.zero, tt = Decimal.zero;
          for (final c in costs.values) {
            tf += c.foodCost;
            tt += c.totalDirect;
          }
          return ReportTable(
            title: k.title,
            subtitle: k.desc,
            columns: ['Recipe', 'Category', 'Yield', 'Food cost', 'Packaging', 'Other', 'Total direct', 'Price', 'Food %'],
            numeric: {3, 4, 5, 6, 7, 8},
            rows: [
              for (final r in rs)
                [
                  r.name + (costs[r.id]!.complete ? '' : ' *'),
                  cats[r.categoryId] ?? '',
                  '${M.num(r.outputQty)} ${Units.short(r.outputUnit)}',
                  _rs(costs[r.id]!.foodCost),
                  _rs(costs[r.id]!.packagingCost),
                  _rs(costs[r.id]!.otherCost),
                  _rs(costs[r.id]!.totalDirect),
                  _rs(r.sellingPrice),
                  _pct(costs[r.id]!.analysis.foodCostPct),
                ],
            ],
            summary: ['Recipes: ${rs.length}', 'Total food cost: Rs. ${_rs(tf)}', 'Total direct cost: Rs. ${_rs(tt)}'],
            note: costs.values.any((c) => !c.complete) ? '* = some costs are missing for this recipe' : null,
          );
        }
        if (k == ReportKind.foodCostPct) {
          rs.sort((a, b) => costs[b.id]!.analysis.foodCostPct!.compareTo(costs[a.id]!.analysis.foodCostPct!));
          final over = rs.where((r) => costs[r.id]!.analysis.overTarget).length;
          return ReportTable(
            title: k.title,
            subtitle: k.desc,
            columns: ['Recipe', 'Food cost', 'Price', 'Food %', 'Target %', 'Suggested price', 'Status'],
            numeric: {1, 2, 3, 4, 5},
            rows: [
              for (final r in rs)
                () {
                  final a = costs[r.id]!.analysis;
                  return [
                    r.name,
                    _rs(a.foodCost),
                    _rs(a.sellingPrice),
                    _pct(a.foodCostPct),
                    _pct(a.targetPct),
                    _rs(a.suggestedPrice),
                    a.overTarget ? 'OVER TARGET' : 'OK',
                  ];
                }(),
            ],
            summary: ['Recipes: ${rs.length}', 'Over target: $over'],
          );
        }
        rs.sort((a, b) => costs[b.id]!.analysis.grossContribution!.compareTo(costs[a.id]!.analysis.grossContribution!));
        var ts = Decimal.zero, tg = Decimal.zero;
        for (final r in rs) {
          ts += r.sellingPrice!;
          tg += costs[r.id]!.analysis.grossContribution!;
        }
        return ReportTable(
          title: k.title,
          subtitle: k.desc,
          columns: ['#', 'Recipe', 'Total direct', 'Price', 'Gross contribution', 'Gross %', 'Food %'],
          numeric: {2, 3, 4, 5, 6},
          rows: [
            for (var n = 0; n < rs.length; n++)
              () {
                final c = costs[rs[n].id]!;
                final a = c.analysis;
                return [
                  '${n + 1}',
                  rs[n].name,
                  _rs(c.totalDirect),
                  _rs(a.sellingPrice),
                  _rs(a.grossContribution),
                  _pct(M.pct(a.grossContribution!, a.sellingPrice!)),
                  _pct(a.foodCostPct),
                ];
              }(),
          ],
          summary: ['Total selling value: Rs. ${_rs(ts)}', 'Total gross contribution: Rs. ${_rs(tg)}'],
          note: 'Gross contribution = selling price − total direct cost. It is not net profit (rent, salaries etc. are not included).',
        );

      case ReportKind.recipeHistory:
        final snaps = await repo.snapshots(bid, from: f.from, to: f.to, recipeId: f.recipeId);
        return ReportTable(
          title: k.title,
          subtitle: '${k.desc} • ${f.label}',
          columns: ['Date', 'Recipe', 'Reason', 'Food cost', 'Total direct', 'Price', 'Food %'],
          numeric: {3, 4, 5, 6},
          rows: [
            for (final s in snaps)
              [
                _d(s.at),
                s.recipeName + (s.complete ? '' : ' *'),
                s.reason,
                _rs(s.foodCost),
                _rs(s.totalCost),
                _rs(s.sellingPrice),
                _pct(s.foodCostPct),
              ],
          ],
          summary: ['Snapshots: ${snaps.length}'],
        );

      case ReportKind.pizzaCost:
        final e = await repo.engine(bid);
        final sizes = {for (final s in await repo.pizzaSizes(bid)) s.id: s};
        final flavours = await repo.pizzaFlavours(bid);
        final rows = <List<String>>[];
        for (final fl in flavours) {
          final rs = e.recipes.values.where((r) => r.pizzaFlavourId == fl.id).toList()
            ..sort((a, b) => (sizes[a.pizzaSizeId]?.sort ?? 99).compareTo(sizes[b.pizzaSizeId]?.sort ?? 99));
          for (final r in rs) {
            final c = e.recipeCost(r.id!);
            final s = sizes[r.pizzaSizeId];
            rows.add([
              fl.name,
              s == null ? r.sizeLabel : '${s.name} ${M.num(s.inches)}"',
              _rs(c.foodCost),
              _rs(c.packagingCost),
              _rs(c.totalDirect),
              _rs(r.sellingPrice),
              _pct(c.analysis.foodCostPct),
              _rs(c.analysis.grossContribution),
            ]);
          }
        }
        return ReportTable(
          title: k.title,
          subtitle: k.desc,
          columns: ['Flavour', 'Size', 'Food cost', 'Packaging', 'Total cost', 'Price', 'Food %', 'Gross'],
          numeric: {2, 3, 4, 5, 6, 7},
          rows: rows,
          summary: ['Flavours: ${flavours.length}'],
        );

      case ReportKind.batchRecipe:
        final e = await repo.engine(bid);
        final rs = e.recipes.values.where((r) => r.isSubRecipe || r.outputUnit != 'pc').toList()..sort((a, b) => a.name.compareTo(b.name));
        return ReportTable(
          title: k.title,
          subtitle: k.desc,
          columns: ['Recipe', 'Batch output', 'Batch cost', 'Cost / KG or L', 'Cost / 100', 'Cost / g or ml'],
          numeric: {2, 3, 4, 5},
          rows: [
            for (final r in rs)
              () {
                final c = e.recipeCost(r.id!);
                final pb = c.foodCostPerBase;
                final mass = c.outputBaseUnit != 'pc';
                return [
                  r.name + (c.complete ? '' : ' *'),
                  '${M.num(r.outputQty)} ${Units.short(r.outputUnit)}',
                  _rs(c.foodCost),
                  mass && pb != null ? _rs(pb * Decimal.fromInt(1000)) : '-',
                  mass && pb != null ? _rs(pb * Decimal.fromInt(100)) : '-',
                  pb == null ? '-' : pb.round(scale: 4).toString(),
                ];
              }(),
          ],
          summary: ['Batch recipes: ${rs.length}'],
        );

      case ReportKind.wastage:
        final ws = await repo.wastage(bid, from: f.from, to: f.to);
        final ings = (await repo.ingredients(bid)).where((i) => i.usableQty != null && i.usableQty! < (i.purchaseQty ?? Decimal.zero));
        final rows = <List<String>>[
          for (final w in ws)
            [
              _d(w.date),
              w.itemName,
              '${M.num(w.purchasedQty)} ${Units.short(w.unit)}',
              '${M.num(w.usableQty)} ${Units.short(w.unit)}',
              '${M.num(w.purchasedQty - w.usableQty)} ${Units.short(w.unit)}',
              _pct(M.pct(w.purchasedQty - w.usableQty, w.purchasedQty)),
              w.totalCost == null || w.usableQty == Decimal.zero ? '-' : _rs(M.div(w.totalCost!, w.usableQty)),
            ],
          for (final i in ings)
            () {
              final c = CostEngine.ingredientCostOf(i);
              return [
                'Current',
                i.name,
                '${M.num(i.purchaseQty)} ${Units.short(i.purchaseUnit)}',
                '${M.num(i.usableQty)} ${Units.short(i.purchaseUnit)}',
                '${M.num(c.wasteQty)} ${Units.short(i.purchaseUnit)}',
                _pct(c.wastePct),
                c.ok && i.usableQty != null ? _rs(M.div(i.purchasePrice!, i.usableQty!)) : '-',
              ];
            }(),
        ];
        return ReportTable(
          title: k.title,
          subtitle: '${k.desc} • ${f.label}',
          columns: ['Date', 'Item', 'Purchased', 'Usable', 'Waste', 'Waste %', 'Usable cost / unit'],
          numeric: {5, 6},
          rows: rows,
          summary: ['Records: ${ws.length}', 'Ingredients with waste set: ${ings.length}'],
        );

      case ReportKind.packagingCost:
        final ps = (await repo.packaging(bid)).where((p) => f.categoryId == null || p.categoryId == f.categoryId).toList();
        final rows = <List<String>>[];
        for (final p in ps) {
          final used = await repo.packagingUsedBy(bid, p.id!);
          rows.add([
            p.name,
            cats[p.categoryId] ?? '',
            '${M.num(p.purchaseQty)} pcs',
            _rs(p.purchasePrice),
            _rs(p.unitCost),
            _rs(p.previousPrice),
            '${used.length}',
          ]);
        }
        return ReportTable(
          title: k.title,
          subtitle: k.desc,
          columns: ['Packaging', 'Category', 'Bought', 'Price', 'Cost / pc', 'Previous price', 'Used in recipes'],
          numeric: {3, 4, 5, 6},
          rows: rows,
          summary: ['Items: ${ps.length}'],
        );

      case ReportKind.priceImpact:
        final ch = await repo.priceChanges(bid, from: f.from, to: f.to);
        final rows = <List<String>>[];
        for (final c in ch) {
          if (c.impacts.isEmpty) {
            rows.add([_d(c.at), c.itemName, '${_rs(c.oldPrice)} > ${_rs(c.newPrice)}', '-', '-', '-', '-']);
          }
          for (final i in c.impacts) {
            rows.add([
              _d(c.at),
              c.itemName,
              '${_rs(c.oldPrice)} > ${_rs(c.newPrice)}',
              i.recipeName,
              '${_rs(i.oldCost)} > ${_rs(i.newCost)}',
              '${i.change > Decimal.zero ? '+' : ''}${_rs(i.change)}',
              i.newPct == null ? '-' : '${_pct(i.newPct)}${i.overTarget ? ' OVER' : ''}',
            ]);
          }
        }
        return ReportTable(
          title: k.title,
          subtitle: '${k.desc} • ${f.label}',
          columns: ['Date', 'Item', 'Price old > new', 'Recipe', 'Cost old > new', 'Change', 'New food %'],
          numeric: {5, 6},
          rows: rows,
          summary: ['Price changes: ${ch.length}'],
          note: 'Old and new costs are saved at the time of the change, so this report does not change later.',
        );
    }
  }
}
