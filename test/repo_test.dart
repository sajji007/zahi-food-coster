import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zahi_food_coster/core/costing.dart';
import 'package:zahi_food_coster/data/backup.dart';
import 'package:zahi_food_coster/data/db.dart';
import 'package:zahi_food_coster/data/repo.dart';

Decimal d(String s) => Decimal.parse(s);

void main() {
  sqfliteFfiInit();
  late Directory tmp;
  late Database db;
  late Repo repo;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('zfc');
    db = await AppDb.open(path: '${tmp.path}/t.db', factory: databaseFactoryFfi);
    repo = Repo(db);
  });
  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  Future<int> addIng(int bid, String name, String qty, String unit, String price, {String base = 'g', String? usable}) =>
      repo.saveIngredient(
        Ingredient(
          businessId: bid,
          name: name,
          baseUnit: base,
          purchaseQty: d(qty),
          purchaseUnit: unit,
          purchasePrice: d(price),
          usableQty: usable == null ? null : d(usable),
        ),
      );

  test('ingredient creation stores decimals exactly and seeds categories', () async {
    final bid = await repo.createBusiness('Lounge Food Café');
    final id = await addIng(bid, 'Mozzarella', '5', 'kg', '4500');
    final i = await repo.ingredient(bid, id);
    expect(i!.purchasePrice, d('4500'));
    expect(CostEngine.ingredientCostOf(i).costPerBase, d('0.9'));
    expect((await repo.categories(bid, 'ingredient')).isNotEmpty, isTrue);
    expect((await repo.pizzaSizes(bid)).map((s) => s.doughG.toString()).toList(), ['170', '350', '550']);
  });

  test('price update keeps history, impact and snapshots', () async {
    final bid = await repo.createBusiness('Lounge');
    final cheese = await addIng(bid, 'Mozzarella', '5', 'kg', '4500');
    final rid = await repo.saveRecipe(
      Recipe(
        businessId: bid,
        name: 'Chicken Pizza',
        sellingPrice: d('950'),
        items: [RecipeItem(type: 'ingredient', refId: cheese, qty: d('100'), unit: 'g')],
      ),
    );
    final snapBefore = await repo.snapshots(bid, recipeId: rid);
    expect(snapBefore.single.foodCost, d('90'));

    final i = (await repo.ingredient(bid, cheese))!;
    i.purchasePrice = d('5000');
    await repo.saveIngredient(i, newPurchase: true);

    final again = (await repo.ingredient(bid, cheese))!;
    expect(again.previousPrice, d('4500'));
    final changes = await repo.priceChanges(bid);
    expect(changes.single.diff, d('500'));
    expect(changes.single.impacts.single.oldCost, d('90'));
    expect(changes.single.impacts.single.newCost, d('100'));
    final hist = await repo.purchases(bid, ingredientId: cheese);
    expect(hist.length, 2);
    // historical snapshot keeps the old value
    final snaps = await repo.snapshots(bid, recipeId: rid);
    expect(snaps.length, 2);
    expect(snaps.last.foodCost, d('90'));
    expect(snaps.first.foodCost, d('100'));
  });

  test('nested recipe and circular reference blocked on save', () async {
    final bid = await repo.createBusiness('Lounge');
    final paste = await addIng(bid, 'Paste', '2', 'kg', '800');
    final sauce = await repo.saveRecipe(
      Recipe(
        businessId: bid,
        name: 'Pizza Sauce',
        outputQty: d('2'),
        outputUnit: 'kg',
        isSubRecipe: true,
        items: [RecipeItem(type: 'ingredient', refId: paste, qty: d('2'), unit: 'kg')],
      ),
    );
    final pizza = await repo.saveRecipe(
      Recipe(
        businessId: bid,
        name: 'Pizza',
        items: [RecipeItem(type: 'recipe', refId: sauce, qty: d('50'), unit: 'g')],
      ),
    );
    var e = await repo.engine(bid);
    expect(e.recipeCost(pizza).foodCost, d('20'));
    final s = e.recipes[sauce]!;
    s.items.add(RecipeItem(type: 'recipe', refId: pizza, qty: d('1'), unit: 'pc'));
    expect(() => repo.saveRecipe(s), throwsArgumentError);
    // price change in sub-recipe ingredient flows up
    final p = (await repo.ingredient(bid, paste))!..purchasePrice = d('1200');
    await repo.saveIngredient(p);
    e = await repo.engine(bid);
    expect(e.recipeCost(pizza).foodCost, d('30'));
    final ch = await repo.priceChanges(bid);
    expect(ch.single.impacts.map((i) => i.recipeName).toSet(), {'Pizza Sauce', 'Pizza'});
  });

  test('pizza flavour creates one recipe per size with dough weight', () async {
    final bid = await repo.createBusiness('Lounge');
    final flour = await addIng(bid, 'Dough', '10', 'kg', '2000');
    final fid = await repo.createPizzaFlavour(
      bid,
      'Fajita',
      dough: RecipeItem(type: 'ingredient', refId: flour, qty: Decimal.one, unit: 'g'),
    );
    final rs = (await repo.recipes(bid)).where((r) => r.pizzaFlavourId == fid).toList();
    expect(rs.length, 3);
    final e = await repo.engine(bid);
    final costs = rs.map((r) => e.recipeCost(r.id!).foodCost.toString()).toSet();
    expect(costs, {'34', '70', '110'});
  });

  test('multi-business data never mixes', () async {
    final a = await repo.createBusiness('Lounge Food Café');
    final b = await repo.createBusiness('Bakery B');
    await addIng(a, 'Cheese', '5', 'kg', '4500');
    await addIng(b, 'Butter', '1', 'kg', '2000');
    await addIng(b, 'Sugar', '1', 'kg', '200');
    expect((await repo.ingredients(a)).map((i) => i.name), ['Cheese']);
    expect((await repo.ingredients(b)).length, 2);
    final butter = (await repo.ingredients(b)).first;
    expect(await repo.ingredient(a, butter.id!), isNull);
    await repo.deleteBusiness(b);
    expect((await repo.ingredients(a)).length, 1);
    expect((await repo.ingredients(b)).length, 0);
  });

  test('wastage records', () async {
    final bid = await repo.createBusiness('Lounge');
    await repo.addWastage(
      bid,
      WastageRecord(itemName: 'Chicken', date: DateTime.now(), purchasedQty: d('10'), usableQty: d('8'), unit: 'kg', totalCost: d('3300')),
    );
    final w = await repo.wastage(bid);
    expect(w.single.purchasedQty - w.single.usableQty, d('2'));
  });

  test('backup and restore round trip, with validation', () async {
    final bid = await repo.createBusiness('Lounge');
    final cheese = await addIng(bid, 'Mozzarella', '5', 'kg', '4500');
    await repo.saveRecipe(
      Recipe(
        businessId: bid,
        name: 'Pizza',
        sellingPrice: d('950'),
        items: [RecipeItem(type: 'ingredient', refId: cheese, qty: d('100'), unit: 'g')],
      ),
    );
    final bytes = await BackupService(db).export();
    final info = BackupService.validate(bytes);
    expect(info.businesses, 1);
    expect(info.recipes, 1);

    // change data, then restore
    await repo.createBusiness('Other');
    await repo.deleteIngredient(bid, cheese);
    await BackupService(db, imagesDir: '${tmp.path}/img').restore(bytes);
    expect((await repo.businesses()).length, 1);
    final e = await repo.engine(bid);
    expect(e.recipeCost(e.recipes.keys.first).foodCost, d('90'));

    expect(() => BackupService.validate('hello'.codeUnits), throwsA(isA<BackupException>()));
    expect(
      () => BackupService.validate('{"app":"zahi_food_coster","schema_version":99,"tables":{}}'.codeUnits),
      throwsA(isA<BackupException>()),
    );
  });

  test('data survives closing and reopening the database (app restart)', () async {
    final bid = await repo.createBusiness('Lounge');
    await addIng(bid, 'Flour', '25', 'kg', '4200');
    await db.close();
    db = await AppDb.open(path: '${tmp.path}/t.db', factory: databaseFactoryFfi);
    repo = Repo(db);
    expect((await repo.ingredients(bid)).single.purchasePrice, d('4200'));
  });
}
