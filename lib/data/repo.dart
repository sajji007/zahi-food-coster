import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:sqflite/sqflite.dart';

import '../core/costing.dart';
import '../core/money.dart';
import '../core/quick_cost.dart';
import '../core/units.dart';

class Business {
  final int id;
  final String name;
  final String owner;
  final String phone;
  final String address;
  final String currency;
  Business(this.id, this.name, this.owner, this.phone, this.address, this.currency);
  factory Business.fromRow(Map<String, Object?> r) => Business(
    r['id'] as int,
    r['name'] as String,
    (r['owner'] ?? '') as String,
    (r['phone'] ?? '') as String,
    (r['address'] ?? '') as String,
    (r['currency'] ?? 'PKR') as String,
  );
}

class Category {
  final int id;
  final String type;
  final String name;
  Category(this.id, this.type, this.name);
}

class PizzaSize {
  int? id;
  String name;
  Decimal inches;
  Decimal doughG;
  int sort;
  PizzaSize({this.id, required this.name, required this.inches, required this.doughG, this.sort = 0});
}

class PizzaFlavour {
  final int id;
  final String name;
  final String notes;
  PizzaFlavour(this.id, this.name, this.notes);
}

class WastageRecord {
  final int? id;
  final int? ingredientId;
  final String itemName;
  final DateTime date;
  final Decimal purchasedQty;
  final Decimal usableQty;
  final String unit;
  final Decimal? totalCost;
  final String notes;
  WastageRecord({
    this.id,
    this.ingredientId,
    required this.itemName,
    required this.date,
    required this.purchasedQty,
    required this.usableQty,
    required this.unit,
    this.totalCost,
    this.notes = '',
  });
}

class Activity {
  final DateTime at;
  final String kind;
  final String text;
  Activity(this.at, this.kind, this.text);
}

class PriceChange {
  final int id;
  final String itemType;
  final int? itemId;
  final String itemName;
  final DateTime at;
  final Decimal? oldPrice;
  final Decimal? newPrice;
  final Decimal? oldUnitCost;
  final Decimal? newUnitCost;
  final String unitLabel;
  final List<ImpactRow> impacts;
  PriceChange(
    this.id,
    this.itemType,
    this.itemId,
    this.itemName,
    this.at,
    this.oldPrice,
    this.newPrice,
    this.oldUnitCost,
    this.newUnitCost,
    this.unitLabel,
    this.impacts,
  );
  Decimal? get diff => oldPrice == null || newPrice == null ? null : newPrice! - oldPrice!;
}

class Snapshot {
  final int? recipeId;
  final String recipeName;
  final String category;
  final DateTime at;
  final String reason;
  final Decimal foodCost;
  final Decimal packagingCost;
  final Decimal otherCost;
  final Decimal totalCost;
  final Decimal? sellingPrice;
  final Decimal? foodCostPct;
  final bool complete;
  Snapshot(
    this.recipeId,
    this.recipeName,
    this.category,
    this.at,
    this.reason,
    this.foodCost,
    this.packagingCost,
    this.otherCost,
    this.totalCost,
    this.sellingPrice,
    this.foodCostPct,
    this.complete,
  );
}

class Purchase {
  final int id;
  final int? ingredientId;
  final String name;
  final DateTime date;
  final Decimal? qty;
  final String unit;
  final Decimal? price;
  final Decimal? usableQty;
  final Decimal? unitCost;
  final String baseUnit;
  final String supplier;
  Purchase(
    this.id,
    this.ingredientId,
    this.name,
    this.date,
    this.qty,
    this.unit,
    this.price,
    this.usableQty,
    this.unitCost,
    this.baseUnit,
    this.supplier,
  );
}

Decimal? _d(Object? v) => v == null || (v is String && v.isEmpty) ? null : M.d(v);
String? _s(Decimal? v) => v?.toString();
String _now() => DateTime.now().toIso8601String();
DateTime? _dt(Object? v) => v == null ? null : DateTime.tryParse(v as String);

/// All data access. Every query is scoped by business id so businesses never mix.
class Repo {
  final Database db;
  Repo(this.db);

  // ---------------------------------------------------------------- business
  Future<List<Business>> businesses() async => (await db.query('businesses', orderBy: 'id')).map(Business.fromRow).toList();

  Future<Business?> business(int id) async {
    final r = await db.query('businesses', where: 'id=?', whereArgs: [id]);
    return r.isEmpty ? null : Business.fromRow(r.first);
  }

  Future<int> createBusiness(String name, {String owner = '', String phone = '', String address = '', bool seed = true}) async {
    return db.transaction((txn) async {
      final id = await txn.insert('businesses', {
        'name': name.trim(),
        'owner': owner,
        'phone': phone,
        'address': address,
        'currency': 'PKR',
        'created_at': _now(),
      });
      if (seed) {
        const cats = {
          'ingredient': ['Dairy', 'Meat', 'Dry', 'Sauces', 'Vegetables', 'Spices', 'Oil', 'Beverages', 'Other'],
          'recipe': ['Pizza', 'Burger', 'Sandwich', 'Fries', 'Sauce', 'Dough', 'Drinks', 'Dessert', 'Other'],
          'packaging': ['Box', 'Cup', 'Bag', 'Tissue', 'Cutlery', 'Other'],
        };
        for (final e in cats.entries) {
          for (final n in e.value) {
            await txn.insert('categories', {'business_id': id, 'type': e.key, 'name': n});
          }
        }
        const sizes = [
          ['Small', '7', '170'],
          ['Medium', '10', '350'],
          ['Large', '12', '550'],
        ];
        for (var i = 0; i < sizes.length; i++) {
          await txn.insert('pizza_sizes', {
            'business_id': id,
            'name': sizes[i][0],
            'inches': sizes[i][1],
            'dough_g': sizes[i][2],
            'sort': i,
          });
        }
        await txn.insert('business_settings', {'business_id': id, 'key': 'target_pct', 'value': '35'});
        await txn.insert('business_settings', {'business_id': id, 'key': 'branding', 'value': '1'});
      }
      await txn.insert('activity_log', {'business_id': id, 'at': _now(), 'kind': 'business', 'text': 'Business created: $name'});
      return id;
    });
  }

  Future<void> updateBusiness(int id, {required String name, String owner = '', String phone = '', String address = ''}) =>
      db.update('businesses', {'name': name.trim(), 'owner': owner, 'phone': phone, 'address': address}, where: 'id=?', whereArgs: [id]);

  Future<void> deleteBusiness(int id) => db.delete('businesses', where: 'id=?', whereArgs: [id]);

  Future<String?> setting(int bid, String key) async {
    final r = await db.query('business_settings', where: 'business_id=? AND key=?', whereArgs: [bid, key]);
    return r.isEmpty ? null : r.first['value'] as String?;
  }

  Future<void> setSetting(int bid, String key, String value) =>
      db.insert('business_settings', {'business_id': bid, 'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<Decimal> targetPct(int bid) async => M.tryParse(await setting(bid, 'target_pct')) ?? Decimal.fromInt(35);

  // ---------------------------------------------------------------- categories
  Future<List<Category>> categories(int bid, String type) async => (await db.query(
    'categories',
    where: 'business_id=? AND type=?',
    whereArgs: [bid, type],
    orderBy: 'name COLLATE NOCASE',
  )).map((r) => Category(r['id'] as int, r['type'] as String, r['name'] as String)).toList();

  Future<Map<int, String>> categoryNames(int bid) async => {
    for (final r in await db.query('categories', where: 'business_id=?', whereArgs: [bid])) r['id'] as int: r['name'] as String,
  };

  Future<int> addCategory(int bid, String type, String name) =>
      db.insert('categories', {'business_id': bid, 'type': type, 'name': name.trim()});

  Future<void> renameCategory(int id, String name) => db.update('categories', {'name': name.trim()}, where: 'id=?', whereArgs: [id]);

  Future<void> deleteCategory(int id) => db.delete('categories', where: 'id=?', whereArgs: [id]);

  // ---------------------------------------------------------------- activity
  Future<void> log(int bid, String kind, String text, [DatabaseExecutor? ex]) =>
      (ex ?? db).insert('activity_log', {'business_id': bid, 'at': _now(), 'kind': kind, 'text': text});

  Future<List<Activity>> activity(int bid, {int limit = 15}) async => (await db.query(
    'activity_log',
    where: 'business_id=?',
    whereArgs: [bid],
    orderBy: 'id DESC',
    limit: limit,
  )).map((r) => Activity(DateTime.parse(r['at'] as String), r['kind'] as String, r['text'] as String)).toList();

  // ---------------------------------------------------------------- ingredients
  Future<List<Ingredient>> ingredients(int bid) async {
    final rows = await db.query('ingredients', where: 'business_id=?', whereArgs: [bid], orderBy: 'name COLLATE NOCASE');
    final conv = await db.rawQuery(
      'SELECT c.* FROM ingredient_conversions c JOIN ingredients i ON i.id=c.ingredient_id WHERE i.business_id=?',
      [bid],
    );
    final byIng = <int, Map<String, Decimal>>{};
    for (final c in conv) {
      byIng.putIfAbsent(c['ingredient_id'] as int, () => {})[c['unit'] as String] = M.d(c['factor']);
    }
    return rows.map((r) => _ingFromRow(r, byIng[r['id']] ?? {})).toList();
  }

  Future<Ingredient?> ingredient(int bid, int id) async {
    final r = await db.query('ingredients', where: 'business_id=? AND id=?', whereArgs: [bid, id]);
    if (r.isEmpty) return null;
    final conv = await db.query('ingredient_conversions', where: 'ingredient_id=?', whereArgs: [id]);
    return _ingFromRow(r.first, {for (final c in conv) c['unit'] as String: M.d(c['factor'])});
  }

  Ingredient _ingFromRow(Map<String, Object?> r, Map<String, Decimal> conv) => Ingredient(
    id: r['id'] as int,
    businessId: r['business_id'] as int,
    name: r['name'] as String,
    categoryId: r['category_id'] as int?,
    brand: (r['brand'] ?? '') as String,
    supplier: (r['supplier'] ?? '') as String,
    baseUnit: r['base_unit'] as String,
    purchaseDate: _dt(r['purchase_date']),
    purchaseQty: _d(r['purchase_qty']),
    purchaseUnit: r['purchase_unit'] as String,
    purchasePrice: _d(r['purchase_price']),
    usableQty: _d(r['usable_qty']),
    previousPrice: _d(r['previous_price']),
    notes: (r['notes'] ?? '') as String,
    imagePath: r['image_path'] as String?,
    conversions: conv,
    updatedAt: _dt(r['updated_at']),
  );

  Map<String, Object?> _ingRow(Ingredient i) => {
    'business_id': i.businessId,
    'name': i.name.trim(),
    'category_id': i.categoryId,
    'brand': i.brand,
    'supplier': i.supplier,
    'base_unit': i.baseUnit,
    'purchase_date': i.purchaseDate?.toIso8601String(),
    'purchase_qty': _s(i.purchaseQty),
    'purchase_unit': i.purchaseUnit,
    'purchase_price': _s(i.purchasePrice),
    'usable_qty': _s(i.usableQty),
    'previous_price': _s(i.previousPrice),
    'notes': i.notes,
    'image_path': i.imagePath,
    'updated_at': _now(),
  };

  /// Saves an ingredient. When its usable unit cost changes, the old and
  /// new price, the affected recipes and their cost impact are recorded, and
  /// cost snapshots are stored so historical reports never change silently.
  Future<int> saveIngredient(Ingredient i, {bool newPurchase = false}) async {
    final bid = i.businessId;
    final before = await engine(bid);
    final old = i.id == null ? null : before.ingredients[i.id];
    final oldCost = old == null ? null : CostEngine.ingredientCostOf(old).costPerBase;
    late int id;
    await db.transaction((txn) async {
      if (old != null && old.purchasePrice != null && i.purchasePrice != old.purchasePrice) {
        i.previousPrice = old.purchasePrice;
      }
      final row = _ingRow(i);
      if (i.id == null) {
        row['created_at'] = _now();
        id = await txn.insert('ingredients', row);
        i.id = id;
      } else {
        id = i.id!;
        await txn.update('ingredients', row, where: 'id=? AND business_id=?', whereArgs: [id, bid]);
      }
      await txn.delete('ingredient_conversions', where: 'ingredient_id=?', whereArgs: [id]);
      for (final e in i.conversions.entries) {
        await txn.insert('ingredient_conversions', {'ingredient_id': id, 'unit': e.key, 'factor': e.value.toString()});
      }
      final ic = CostEngine.ingredientCostOf(i);
      final priceChanged =
          old == null ||
          old.purchasePrice != i.purchasePrice ||
          old.purchaseQty != i.purchaseQty ||
          old.purchaseUnit != i.purchaseUnit ||
          old.usableQty != i.usableQty;
      if ((newPurchase || priceChanged) && i.purchasePrice != null) {
        await txn.insert('ingredient_purchases', {
          'business_id': bid,
          'ingredient_id': id,
          'ingredient_name': i.name,
          'date': (i.purchaseDate ?? DateTime.now()).toIso8601String(),
          'qty': _s(i.purchaseQty),
          'unit': i.purchaseUnit,
          'price': _s(i.purchasePrice),
          'usable_qty': _s(i.usableQty),
          'unit_cost': _s(ic.costPerBase),
          'base_unit': i.baseUnit,
          'supplier': i.supplier,
          'brand': i.brand,
        });
      }
      await log(bid, 'ingredient', old == null ? 'Ingredient added: ${i.name}' : 'Ingredient updated: ${i.name}', txn);
    });
    final newCost = CostEngine.ingredientCostOf(i).costPerBase;
    if (old != null && oldCost != newCost) {
      final after = await engine(bid);
      final affected = after.recipesUsingIngredient(id);
      await _recordPriceChange(
        bid: bid,
        type: 'ingredient',
        itemId: id,
        name: i.name,
        oldPrice: old.purchasePrice,
        newPrice: i.purchasePrice,
        oldUnit: oldCost,
        newUnit: newCost,
        unitLabel: '${old.purchaseUnit}→${i.purchaseUnit}; per ${i.baseUnit}',
        before: before,
        after: after,
        affected: affected,
        useTotal: false,
      );
    }
    return id;
  }

  Future<void> _recordPriceChange({
    required int bid,
    required String type,
    required int itemId,
    required String name,
    Decimal? oldPrice,
    Decimal? newPrice,
    Decimal? oldUnit,
    Decimal? newUnit,
    required String unitLabel,
    required CostEngine before,
    required CostEngine after,
    required Set<int> affected,
    required bool useTotal,
  }) async {
    await db.transaction((txn) async {
      final cid = await txn.insert('price_changes', {
        'business_id': bid,
        'item_type': type,
        'item_id': itemId,
        'item_name': name,
        'at': _now(),
        'old_price': _s(oldPrice),
        'new_price': _s(newPrice),
        'old_unit_cost': _s(oldUnit),
        'new_unit_cost': _s(newUnit),
        'unit_label': unitLabel,
      });
      for (final rid in affected) {
        final r = after.recipes[rid]!;
        final o = before.recipes.containsKey(rid) ? before.recipeCost(rid) : null;
        final n = after.recipeCost(rid);
        await txn.insert('price_impacts', {
          'change_id': cid,
          'recipe_id': rid,
          'recipe_name': r.name,
          'old_cost': (useTotal ? o?.totalDirect : o?.foodCost)?.toString() ?? '0',
          'new_cost': (useTotal ? n.totalDirect : n.foodCost).toString(),
          'selling_price': _s(r.sellingPrice),
          'target_pct': _s(n.targetPct),
        });
      }
    });
    final cats = await categoryNames(bid);
    for (final rid in affected) {
      await _snapshot(bid, after, rid, cats, 'Price change: $name');
    }
    if (affected.isNotEmpty) {
      await log(bid, 'price', 'Price of $name changed, ${affected.length} recipe(s) affected');
    }
  }

  Future<void> _snapshot(int bid, CostEngine e, int rid, Map<int, String> cats, String reason) async {
    final r = e.recipes[rid];
    if (r == null) return;
    final c = e.recipeCost(rid);
    final a = c.analysis;
    await db.insert('recipe_snapshots', {
      'business_id': bid,
      'recipe_id': rid,
      'recipe_name': r.name,
      'category': cats[r.categoryId] ?? '',
      'at': _now(),
      'reason': reason,
      'food_cost': c.foodCost.toString(),
      'packaging_cost': c.packagingCost.toString(),
      'other_cost': c.otherCost.toString(),
      'total_cost': c.totalDirect.toString(),
      'selling_price': _s(r.sellingPrice),
      'food_cost_pct': _s(a.foodCostPct),
      'complete': c.complete ? 1 : 0,
      'detail': jsonEncode([
        for (final l in [...c.lines, ...c.packLines, ...c.extraLines])
          {'n': l.name, 'q': l.qty.toString(), 'u': l.unit, 'c': l.cost?.toString()},
      ]),
    });
  }

  Future<void> deleteIngredient(int bid, int id) async {
    final i = await ingredient(bid, id);
    await db.delete('ingredients', where: 'id=? AND business_id=?', whereArgs: [id, bid]);
    if (i != null) await log(bid, 'ingredient', 'Ingredient deleted: ${i.name}');
  }

  Future<List<Purchase>> purchases(int bid, {int? ingredientId, DateTime? from, DateTime? to}) async {
    final where = <String>['business_id=?'];
    final args = <Object?>[bid];
    if (ingredientId != null) {
      where.add('ingredient_id=?');
      args.add(ingredientId);
    }
    if (from != null) {
      where.add('date>=?');
      args.add(from.toIso8601String());
    }
    if (to != null) {
      where.add('date<?');
      args.add(to.toIso8601String());
    }
    final rows = await db.query('ingredient_purchases', where: where.join(' AND '), whereArgs: args, orderBy: 'date DESC, id DESC');
    return rows
        .map(
          (r) => Purchase(
            r['id'] as int,
            r['ingredient_id'] as int?,
            r['ingredient_name'] as String,
            DateTime.parse(r['date'] as String),
            _d(r['qty']),
            (r['unit'] ?? '') as String,
            _d(r['price']),
            _d(r['usable_qty']),
            _d(r['unit_cost']),
            (r['base_unit'] ?? 'g') as String,
            (r['supplier'] ?? '') as String,
          ),
        )
        .toList();
  }

  // ---------------------------------------------------------------- packaging
  Future<List<Packaging>> packaging(int bid) async =>
      (await db.query('packaging', where: 'business_id=?', whereArgs: [bid], orderBy: 'name COLLATE NOCASE'))
          .map(
            (r) => Packaging(
              id: r['id'] as int,
              businessId: bid,
              name: r['name'] as String,
              categoryId: r['category_id'] as int?,
              purchaseQty: _d(r['purchase_qty']),
              purchasePrice: _d(r['purchase_price']),
              previousPrice: _d(r['previous_price']),
              supplier: (r['supplier'] ?? '') as String,
              notes: (r['notes'] ?? '') as String,
              updatedAt: _dt(r['updated_at']),
            ),
          )
          .toList();

  Future<int> savePackaging(Packaging p) async {
    final bid = p.businessId;
    final before = await engine(bid);
    final old = p.id == null ? null : before.packaging[p.id];
    if (old != null && old.purchasePrice != null && old.purchasePrice != p.purchasePrice) {
      p.previousPrice = old.purchasePrice;
    }
    final row = {
      'business_id': bid,
      'name': p.name.trim(),
      'category_id': p.categoryId,
      'purchase_qty': _s(p.purchaseQty),
      'purchase_price': _s(p.purchasePrice),
      'previous_price': _s(p.previousPrice),
      'supplier': p.supplier,
      'notes': p.notes,
      'updated_at': _now(),
    };
    int id;
    if (p.id == null) {
      row['created_at'] = _now();
      id = await db.insert('packaging', row);
      p.id = id;
    } else {
      id = p.id!;
      await db.update('packaging', row, where: 'id=? AND business_id=?', whereArgs: [id, bid]);
    }
    if (old == null || old.unitCost != p.unitCost) {
      await db.insert('packaging_purchases', {
        'business_id': bid,
        'packaging_id': id,
        'packaging_name': p.name,
        'date': _now(),
        'qty': _s(p.purchaseQty),
        'price': _s(p.purchasePrice),
        'unit_cost': _s(p.unitCost),
      });
    }
    await log(bid, 'packaging', old == null ? 'Packaging added: ${p.name}' : 'Packaging updated: ${p.name}');
    if (old != null && old.unitCost != p.unitCost) {
      final after = await engine(bid);
      await _recordPriceChange(
        bid: bid,
        type: 'packaging',
        itemId: id,
        name: p.name,
        oldPrice: old.purchasePrice,
        newPrice: p.purchasePrice,
        oldUnit: old.unitCost,
        newUnit: p.unitCost,
        unitLabel: 'per piece',
        before: before,
        after: after,
        affected: after.recipesUsingPackaging(id),
        useTotal: true,
      );
    }
    return id;
  }

  Future<void> deletePackaging(int bid, int id) async {
    await db.delete('packaging', where: 'id=? AND business_id=?', whereArgs: [id, bid]);
    await log(bid, 'packaging', 'Packaging deleted');
  }

  // ---------------------------------------------------------------- recipes
  Future<List<Recipe>> recipes(int bid) async {
    final rows = await db.query('recipes', where: 'business_id=?', whereArgs: [bid], orderBy: 'name COLLATE NOCASE');
    final items = await db.rawQuery(
      'SELECT i.* FROM recipe_items i JOIN recipes r ON r.id=i.recipe_id WHERE r.business_id=? ORDER BY i.sort, i.id',
      [bid],
    );
    final packs = await db.rawQuery(
      'SELECT p.* FROM recipe_packaging p JOIN recipes r ON r.id=p.recipe_id WHERE r.business_id=? ORDER BY p.id',
      [bid],
    );
    final extras = await db.rawQuery(
      'SELECT e.* FROM recipe_extras e JOIN recipes r ON r.id=e.recipe_id WHERE r.business_id=? ORDER BY e.id',
      [bid],
    );
    final itemsBy = <int, List<RecipeItem>>{};
    for (final i in items) {
      itemsBy
          .putIfAbsent(i['recipe_id'] as int, () => [])
          .add(
            RecipeItem(
              id: i['id'] as int,
              type: i['type'] as String,
              refId: i['ref_id'] as int,
              qty: M.d(i['qty']),
              unit: i['unit'] as String,
            ),
          );
    }
    final packsBy = <int, List<RecipePack>>{};
    for (final p in packs) {
      packsBy.putIfAbsent(p['recipe_id'] as int, () => []).add(RecipePack(packagingId: p['packaging_id'] as int, qty: M.d(p['qty'])));
    }
    final extrasBy = <int, List<RecipeExtra>>{};
    for (final e in extras) {
      extrasBy
          .putIfAbsent(e['recipe_id'] as int, () => [])
          .add(RecipeExtra(kind: e['kind'] as String, label: (e['label'] ?? '') as String, amount: M.d(e['amount'])));
    }
    return rows.map((r) {
      final id = r['id'] as int;
      return Recipe(
        id: id,
        businessId: bid,
        name: r['name'] as String,
        categoryId: r['category_id'] as int?,
        imagePath: r['image_path'] as String?,
        sizeLabel: (r['size_label'] ?? '') as String,
        outputQty: M.d(r['output_qty']),
        outputUnit: r['output_unit'] as String,
        servings: M.d(r['servings']),
        instructions: (r['instructions'] ?? '') as String,
        sellingPrice: _d(r['selling_price']),
        targetPct: _d(r['target_pct']),
        parentId: r['parent_id'] as int?,
        pizzaFlavourId: r['pizza_flavour_id'] as int?,
        pizzaSizeId: r['pizza_size_id'] as int?,
        isSubRecipe: (r['is_sub_recipe'] as int) == 1,
        items: itemsBy[id] ?? [],
        packs: packsBy[id] ?? [],
        extras: extrasBy[id] ?? [],
        updatedAt: _dt(r['updated_at']),
      );
    }).toList();
  }

  /// Saves a recipe after checking it does not use itself (directly or
  /// through sub-recipes). Throws [ArgumentError] on a circular reference.
  Future<int> saveRecipe(Recipe r, {String reason = 'Saved'}) async {
    final bid = r.businessId;
    final pre = await engine(bid);
    for (final it in r.items) {
      if (it.type == 'recipe' && pre.wouldCreateCycle(r.id, it.refId)) {
        throw ArgumentError('Circular recipe: ${pre.recipes[it.refId]?.name ?? 'sub-recipe'} already uses ${r.name}');
      }
    }
    late int id;
    await db.transaction((txn) async {
      final row = {
        'business_id': bid,
        'name': r.name.trim(),
        'category_id': r.categoryId,
        'image_path': r.imagePath,
        'size_label': r.sizeLabel,
        'output_qty': r.outputQty.toString(),
        'output_unit': r.outputUnit,
        'servings': r.servings.toString(),
        'instructions': r.instructions,
        'selling_price': _s(r.sellingPrice),
        'target_pct': _s(r.targetPct),
        'parent_id': r.parentId,
        'pizza_flavour_id': r.pizzaFlavourId,
        'pizza_size_id': r.pizzaSizeId,
        'is_sub_recipe': r.isSubRecipe ? 1 : 0,
        'updated_at': _now(),
      };
      if (r.id == null) {
        row['created_at'] = _now();
        id = await txn.insert('recipes', row);
        r.id = id;
      } else {
        id = r.id!;
        await txn.update('recipes', row, where: 'id=? AND business_id=?', whereArgs: [id, bid]);
      }
      await txn.delete('recipe_items', where: 'recipe_id=?', whereArgs: [id]);
      await txn.delete('recipe_packaging', where: 'recipe_id=?', whereArgs: [id]);
      await txn.delete('recipe_extras', where: 'recipe_id=?', whereArgs: [id]);
      for (var k = 0; k < r.items.length; k++) {
        final it = r.items[k];
        await txn.insert('recipe_items', {
          'recipe_id': id,
          'type': it.type,
          'ref_id': it.refId,
          'qty': it.qty.toString(),
          'unit': it.unit,
          'sort': k,
        });
      }
      for (final p in r.packs) {
        await txn.insert('recipe_packaging', {'recipe_id': id, 'packaging_id': p.packagingId, 'qty': p.qty.toString()});
      }
      for (final e in r.extras) {
        await txn.insert('recipe_extras', {'recipe_id': id, 'kind': e.kind, 'label': e.label, 'amount': e.amount.toString()});
      }
      await log(bid, 'recipe', 'Recipe ${reason.toLowerCase()}: ${r.name}', txn);
    });
    final e = await engine(bid);
    final cats = await categoryNames(bid);
    await _snapshot(bid, e, id, cats, reason);
    // Recipes that use this one as a sub-recipe now cost differently.
    final parents = e.recipesUsingRecipe(id);
    if (parents.isNotEmpty) {
      final oldC = pre.recipes.containsKey(id) ? pre.recipeCost(id).foodCostPerBase : null;
      final newC = e.recipeCost(id).foodCostPerBase;
      if (oldC != newC) {
        for (final pid in parents) {
          await _snapshot(bid, e, pid, cats, 'Sub-recipe changed: ${r.name}');
        }
      }
    }
    return id;
  }

  Future<int> duplicateRecipe(Recipe r, {String? name, bool asVariation = false}) async {
    final c = r.copy(keepId: false);
    c.name = name ?? '${r.name} (copy)';
    c.parentId = asVariation ? r.id : null;
    return saveRecipe(c, reason: asVariation ? 'Variation created' : 'Duplicated');
  }

  /// Recipes that use [id] as a sub-recipe (deleting it would break them).
  Future<List<String>> recipeUsedBy(int bid, int id) async {
    final e = await engine(bid);
    return [for (final pid in e.recipesUsingRecipe(id)) e.recipes[pid]!.name];
  }

  Future<List<String>> ingredientUsedBy(int bid, int id) async {
    final rows = await db.rawQuery(
      "SELECT DISTINCT r.name FROM recipe_items i JOIN recipes r ON r.id=i.recipe_id WHERE r.business_id=? AND i.type='ingredient' AND i.ref_id=?",
      [bid, id],
    );
    return rows.map((r) => r['name'] as String).toList();
  }

  Future<List<String>> packagingUsedBy(int bid, int id) async {
    final rows = await db.rawQuery(
      'SELECT DISTINCT r.name FROM recipe_packaging p JOIN recipes r ON r.id=p.recipe_id WHERE r.business_id=? AND p.packaging_id=?',
      [bid, id],
    );
    return rows.map((r) => r['name'] as String).toList();
  }

  Future<void> deleteRecipe(int bid, int id) async {
    final r = await db.query('recipes', where: 'id=? AND business_id=?', whereArgs: [id, bid]);
    await db.delete('recipes', where: 'id=? AND business_id=?', whereArgs: [id, bid]);
    if (r.isNotEmpty) await log(bid, 'recipe', 'Recipe deleted: ${r.first['name']}');
  }

  // ---------------------------------------------------------------- engine
  Future<CostEngine> engine(int bid) async => CostEngine(
    ingredients: await ingredients(bid),
    recipes: await recipes(bid),
    packaging: await packaging(bid),
    defaultTargetPct: await targetPct(bid),
  );

  // ---------------------------------------------------------------- pizza
  Future<List<PizzaSize>> pizzaSizes(int bid) async =>
      (await db.query('pizza_sizes', where: 'business_id=?', whereArgs: [bid], orderBy: 'sort, id'))
          .map(
            (r) => PizzaSize(
              id: r['id'] as int,
              name: r['name'] as String,
              inches: M.d(r['inches']),
              doughG: M.d(r['dough_g']),
              sort: r['sort'] as int,
            ),
          )
          .toList();

  Future<void> savePizzaSize(int bid, PizzaSize s) async {
    final row = {'business_id': bid, 'name': s.name.trim(), 'inches': s.inches.toString(), 'dough_g': s.doughG.toString(), 'sort': s.sort};
    if (s.id == null) {
      s.id = await db.insert('pizza_sizes', row);
    } else {
      await db.update('pizza_sizes', row, where: 'id=? AND business_id=?', whereArgs: [s.id, bid]);
    }
  }

  Future<void> deletePizzaSize(int bid, int id) => db.delete('pizza_sizes', where: 'id=? AND business_id=?', whereArgs: [id, bid]);

  Future<List<PizzaFlavour>> pizzaFlavours(int bid) async => (await db.query(
    'pizza_flavours',
    where: 'business_id=?',
    whereArgs: [bid],
    orderBy: 'name COLLATE NOCASE',
  )).map((r) => PizzaFlavour(r['id'] as int, r['name'] as String, (r['notes'] ?? '') as String)).toList();

  /// Creates a pizza flavour with one costing recipe for every pizza size.
  /// If [dough] is given (ingredient or sub-recipe), each size gets its
  /// default dough weight pre-filled.
  Future<int> createPizzaFlavour(int bid, String name, {RecipeItem? dough, int? categoryId}) async {
    final fid = await db.insert('pizza_flavours', {'business_id': bid, 'name': name.trim(), 'created_at': _now()});
    for (final s in await pizzaSizes(bid)) {
      final r = Recipe(
        businessId: bid,
        name: '$name (${s.name})',
        categoryId: categoryId,
        sizeLabel: '${s.name} (${M.num(s.inches)} inch)',
        outputQty: Decimal.one,
        outputUnit: 'pc',
        pizzaFlavourId: fid,
        pizzaSizeId: s.id,
        items: dough == null ? [] : [RecipeItem(type: dough.type, refId: dough.refId, qty: s.doughG, unit: 'g')],
      );
      await saveRecipe(r, reason: 'Created');
    }
    await log(bid, 'pizza', 'Pizza flavour added: $name');
    return fid;
  }

  Future<void> deletePizzaFlavour(int bid, int fid) async {
    await db.delete('pizza_flavours', where: 'id=? AND business_id=?', whereArgs: [fid, bid]);
    await log(bid, 'pizza', 'Pizza flavour deleted');
  }

  // ---------------------------------------------------------------- wastage
  Future<List<WastageRecord>> wastage(int bid, {DateTime? from, DateTime? to}) async {
    final where = <String>['business_id=?'];
    final args = <Object?>[bid];
    if (from != null) {
      where.add('date>=?');
      args.add(from.toIso8601String());
    }
    if (to != null) {
      where.add('date<?');
      args.add(to.toIso8601String());
    }
    return (await db.query('wastage_records', where: where.join(' AND '), whereArgs: args, orderBy: 'date DESC, id DESC'))
        .map(
          (r) => WastageRecord(
            id: r['id'] as int,
            ingredientId: r['ingredient_id'] as int?,
            itemName: r['item_name'] as String,
            date: DateTime.parse(r['date'] as String),
            purchasedQty: M.d(r['purchased_qty']),
            usableQty: M.d(r['usable_qty']),
            unit: r['unit'] as String,
            totalCost: _d(r['total_cost']),
            notes: (r['notes'] ?? '') as String,
          ),
        )
        .toList();
  }

  Future<void> addWastage(int bid, WastageRecord w) async {
    await db.insert('wastage_records', {
      'business_id': bid,
      'ingredient_id': w.ingredientId,
      'item_name': w.itemName,
      'date': w.date.toIso8601String(),
      'purchased_qty': w.purchasedQty.toString(),
      'usable_qty': w.usableQty.toString(),
      'unit': w.unit,
      'total_cost': _s(w.totalCost),
      'notes': w.notes,
    });
    await log(bid, 'wastage', 'Wastage recorded: ${w.itemName}');
  }

  Future<void> deleteWastage(int bid, int id) => db.delete('wastage_records', where: 'id=? AND business_id=?', whereArgs: [id, bid]);

  // ---------------------------------------------------------------- quick cost calculator
  Future<List<QuickCost>> quickCosts(int bid) async {
    final rows = await db.query('quick_costs', where: 'business_id=?', whereArgs: [bid], orderBy: 'updated_at DESC, id DESC');
    final items = await db.rawQuery(
      'SELECT i.* FROM quick_cost_items i JOIN quick_costs q ON q.id=i.quick_cost_id WHERE q.business_id=? ORDER BY i.sort, i.id',
      [bid],
    );
    final by = <int, List<QuickLine>>{};
    for (final i in items) {
      by.putIfAbsent(i['quick_cost_id'] as int, () => []).add(QuickLine(name: i['name'] as String, amount: _d(i['amount'])));
    }
    return [
      for (final r in rows)
        QuickCost(
          id: r['id'] as int,
          businessId: bid,
          name: r['name'] as String,
          sellingPrice: _d(r['selling_price']),
          notes: (r['notes'] ?? '') as String,
          lines: by[r['id']] ?? [],
          updatedAt: _dt(r['updated_at']),
        ),
    ];
  }

  /// Saves a quick cost sheet. Empty rows (no name and no price) are dropped.
  Future<int> saveQuickCost(QuickCost q) async {
    final bid = q.businessId;
    late int id;
    await db.transaction((txn) async {
      final row = {'business_id': bid, 'name': q.name.trim(), 'selling_price': _s(q.sellingPrice), 'notes': q.notes, 'updated_at': _now()};
      if (q.id == null) {
        row['created_at'] = _now();
        id = await txn.insert('quick_costs', row);
        q.id = id;
      } else {
        id = q.id!;
        await txn.update('quick_costs', row, where: 'id=? AND business_id=?', whereArgs: [id, bid]);
      }
      await txn.delete('quick_cost_items', where: 'quick_cost_id=?', whereArgs: [id]);
      var k = 0;
      for (final l in q.lines) {
        if (l.name.trim().isEmpty && l.amount == null) continue;
        await txn.insert('quick_cost_items', {
          'quick_cost_id': id,
          'name': l.name.trim(),
          'amount': l.amount?.toString() ?? '',
          'sort': k++,
        });
      }
      await log(bid, 'quick', 'Quick cost saved: ${q.name} = ${M.rs(q.total)}', txn);
    });
    return id;
  }

  Future<void> deleteQuickCost(int bid, int id) => db.delete('quick_costs', where: 'id=? AND business_id=?', whereArgs: [id, bid]);

  // ---------------------------------------------------------------- history
  Future<List<Snapshot>> snapshots(int bid, {DateTime? from, DateTime? to, int? recipeId}) async {
    final where = <String>['business_id=?'];
    final args = <Object?>[bid];
    if (from != null) {
      where.add('at>=?');
      args.add(from.toIso8601String());
    }
    if (to != null) {
      where.add('at<?');
      args.add(to.toIso8601String());
    }
    if (recipeId != null) {
      where.add('recipe_id=?');
      args.add(recipeId);
    }
    return (await db.query('recipe_snapshots', where: where.join(' AND '), whereArgs: args, orderBy: 'at DESC, id DESC'))
        .map(
          (r) => Snapshot(
            r['recipe_id'] as int?,
            r['recipe_name'] as String,
            (r['category'] ?? '') as String,
            DateTime.parse(r['at'] as String),
            (r['reason'] ?? '') as String,
            M.d(r['food_cost']),
            M.d(r['packaging_cost']),
            M.d(r['other_cost']),
            M.d(r['total_cost']),
            _d(r['selling_price']),
            _d(r['food_cost_pct']),
            (r['complete'] as int) == 1,
          ),
        )
        .toList();
  }

  Future<List<PriceChange>> priceChanges(int bid, {DateTime? from, DateTime? to, int limit = 500}) async {
    final where = <String>['business_id=?'];
    final args = <Object?>[bid];
    if (from != null) {
      where.add('at>=?');
      args.add(from.toIso8601String());
    }
    if (to != null) {
      where.add('at<?');
      args.add(to.toIso8601String());
    }
    final rows = await db.query('price_changes', where: where.join(' AND '), whereArgs: args, orderBy: 'at DESC, id DESC', limit: limit);
    final out = <PriceChange>[];
    for (final r in rows) {
      final imp = await db.query('price_impacts', where: 'change_id=?', whereArgs: [r['id']]);
      out.add(
        PriceChange(
          r['id'] as int,
          r['item_type'] as String,
          r['item_id'] as int?,
          r['item_name'] as String,
          DateTime.parse(r['at'] as String),
          _d(r['old_price']),
          _d(r['new_price']),
          _d(r['old_unit_cost']),
          _d(r['new_unit_cost']),
          (r['unit_label'] ?? '') as String,
          [
            for (final i in imp)
              ImpactRow(
                (i['recipe_id'] ?? 0) as int,
                i['recipe_name'] as String,
                M.d(i['old_cost']),
                M.d(i['new_cost']),
                _d(i['selling_price']),
                _d(i['target_pct']),
              ),
          ],
        ),
      );
    }
    return out;
  }

  /// Helper used by the UI to show the unit cost the user cares about.
  static String unitCostLabel(IngredientCost c) {
    if (c.costPerBase == null) return '—';
    if (c.baseUnit == 'pc') return '${M.unitRs(c.costPerBase)} / pc';
    final big = c.baseUnit == 'g' ? 'kg' : 'L';
    return '${M.rs(c.costPerThousand)} / $big  (${M.unitRs(c.costPerBase)} / ${Units.short(c.baseUnit)})';
  }
}
