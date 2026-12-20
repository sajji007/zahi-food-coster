import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zahi_food_coster/core/costing.dart';
import 'package:zahi_food_coster/data/db.dart';
import 'package:zahi_food_coster/data/export.dart';
import 'package:zahi_food_coster/data/reports.dart';
import 'package:zahi_food_coster/data/repo.dart';

Decimal d(String s) => Decimal.parse(s);

void main() {
  sqfliteFfiInit();
  late Directory tmp;
  late Database db;
  late Repo repo;
  late int bid;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('zfcx');
    db = await AppDb.open(path: '${tmp.path}/x.db', factory: databaseFactoryFfi);
    repo = Repo(db);
    bid = await repo.createBusiness('Lounge Food Café');
    final cheese = await repo.saveIngredient(
      Ingredient(businessId: bid, name: 'Mozzarella', purchaseQty: d('5'), purchaseUnit: 'kg', purchasePrice: d('4500')),
    );
    final chicken = await repo.saveIngredient(
      Ingredient(businessId: bid, name: 'Chicken', purchaseQty: d('10'), purchaseUnit: 'kg', purchasePrice: d('3300'), usableQty: d('8')),
    );
    final box = await repo.savePackaging(Packaging(businessId: bid, name: 'Pizza Box', purchaseQty: d('100'), purchasePrice: d('3500')));
    await repo.saveRecipe(
      Recipe(
        businessId: bid,
        name: 'Chicken Pizza',
        sellingPrice: d('950'),
        items: [
          RecipeItem(type: 'ingredient', refId: cheese, qty: d('100'), unit: 'g'),
          RecipeItem(type: 'ingredient', refId: chicken, qty: d('80'), unit: 'g'),
        ],
        packs: [RecipePack(packagingId: box, qty: d('1'))],
      ),
    );
    final i = (await repo.ingredient(bid, cheese))!..purchasePrice = d('5000');
    await repo.saveIngredient(i, newPurchase: true);
    await repo.addWastage(
      bid,
      WastageRecord(itemName: 'Chicken', date: DateTime.now(), purchasedQty: d('10'), usableQty: d('8'), unit: 'kg', totalCost: d('3300')),
    );
    await repo.createPizzaFlavour(bid, 'Fajita');
  });
  tearDownAll(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  test('every report builds from real data', () async {
    for (final k in ReportKind.values) {
      final r = await Reports.build(repo, bid, k, const ReportFilter());
      expect(r.columns, isNotEmpty, reason: k.title);
      for (final row in r.rows) {
        expect(row.length, r.columns.length, reason: k.title);
      }
    }
    final rc = await Reports.build(repo, bid, ReportKind.recipeCost, const ReportFilter());
    final pizza = rc.rows.firstWhere((r) => r[0] == 'Chicken Pizza');
    expect(pizza[3], '133.00'); // 100 g cheese @1.00 + 80 g chicken @0.4125
    expect(pizza[4], '35.00');
    final impact = await Reports.build(repo, bid, ReportKind.priceImpact, const ReportFilter());
    expect(impact.rows.any((r) => r[3] == 'Chicken Pizza' && r[5] == '+10.00'), isTrue);
  });

  test('date filter excludes old records', () async {
    final future = DateTime.now().add(const Duration(days: 2));
    final r = await Reports.build(
      repo,
      bid,
      ReportKind.purchaseHistory,
      ReportFilter(from: future, to: future.add(const Duration(days: 1))),
    );
    expect(r.rows, isEmpty);
    final all = await Reports.build(repo, bid, ReportKind.purchaseHistory, const ReportFilter());
    expect(all.rows.length, greaterThanOrEqualTo(3));
  });

  test('PDF export produces a valid PDF', () async {
    final f = pw.Font.ttf(File('assets/fonts/DejaVuSans.ttf').readAsBytesSync().buffer.asByteData());
    final b = pw.Font.ttf(File('assets/fonts/DejaVuSans-Bold.ttf').readAsBytesSync().buffer.asByteData());
    for (final k in ReportKind.values) {
      final r = await Reports.build(repo, bid, k, const ReportFilter());
      final bytes = await Exporter.pdf(r, business: 'Lounge Food Café', font: f, bold: b);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    }
  });

  test('Excel export produces an xlsx file', () async {
    final r = await Reports.build(repo, bid, ReportKind.profitability, const ReportFilter());
    final bytes = Exporter.excel(r, business: 'Lounge');
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(2)), 'PK'); // zip container
  });
}
