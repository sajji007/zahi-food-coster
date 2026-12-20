import 'package:decimal/decimal.dart';

import 'money.dart';
import 'units.dart';

// ---------------------------------------------------------------------------
// Plain data classes used by the costing engine. They are filled from SQLite
// by the repository, but the engine itself has no database code, so every
// calculation can be unit tested.
// ---------------------------------------------------------------------------

class Ingredient {
  int? id;
  int businessId;
  String name;
  int? categoryId;
  String brand;
  String supplier;

  /// 'g', 'ml' or 'pc' — the unit all costing for this item is done in.
  String baseUnit;
  DateTime? purchaseDate;
  Decimal? purchaseQty;
  String purchaseUnit;
  Decimal? purchasePrice;

  /// Usable (cleaned) quantity in [purchaseUnit]. Null = everything usable.
  Decimal? usableQty;
  Decimal? previousPrice;
  String notes;
  String? imagePath;

  /// Item specific unit sizes: unit code -> base units in one of it.
  /// e.g. {'packet': 400} means 1 packet = 400 g.
  Map<String, Decimal> conversions;
  DateTime? updatedAt;

  Ingredient({
    this.id,
    required this.businessId,
    required this.name,
    this.categoryId,
    this.brand = '',
    this.supplier = '',
    this.baseUnit = 'g',
    this.purchaseDate,
    this.purchaseQty,
    this.purchaseUnit = 'kg',
    this.purchasePrice,
    this.usableQty,
    this.previousPrice,
    this.notes = '',
    this.imagePath,
    Map<String, Decimal>? conversions,
    this.updatedAt,
  }) : conversions = conversions ?? {};

  Ingredient copy() => Ingredient(
    id: id,
    businessId: businessId,
    name: name,
    categoryId: categoryId,
    brand: brand,
    supplier: supplier,
    baseUnit: baseUnit,
    purchaseDate: purchaseDate,
    purchaseQty: purchaseQty,
    purchaseUnit: purchaseUnit,
    purchasePrice: purchasePrice,
    usableQty: usableQty,
    previousPrice: previousPrice,
    notes: notes,
    imagePath: imagePath,
    conversions: Map.of(conversions),
    updatedAt: updatedAt,
  );
}

class Packaging {
  int? id;
  int businessId;
  String name;
  int? categoryId;

  /// Pieces bought, e.g. 100 boxes.
  Decimal? purchaseQty;
  Decimal? purchasePrice;
  Decimal? previousPrice;
  String supplier;
  String notes;
  DateTime? updatedAt;

  Packaging({
    this.id,
    required this.businessId,
    required this.name,
    this.categoryId,
    this.purchaseQty,
    this.purchasePrice,
    this.previousPrice,
    this.supplier = '',
    this.notes = '',
    this.updatedAt,
  });

  /// Cost of one piece, or null when price or quantity is missing.
  Decimal? get unitCost {
    if (purchasePrice == null || purchaseQty == null) return null;
    if (purchasePrice! < Decimal.zero || purchaseQty! <= Decimal.zero) return null;
    return M.div(purchasePrice!, purchaseQty!);
  }
}

class RecipeItem {
  int? id;

  /// 'ingredient' or 'recipe' (a sub-recipe such as Pizza Sauce).
  String type;
  int refId;
  Decimal qty;
  String unit;
  RecipeItem({this.id, required this.type, required this.refId, required this.qty, required this.unit});
  RecipeItem copy() => RecipeItem(id: id, type: type, refId: refId, qty: qty, unit: unit);
}

class RecipePack {
  int packagingId;
  Decimal qty;
  RecipePack({required this.packagingId, required this.qty});
  RecipePack copy() => RecipePack(packagingId: packagingId, qty: qty);
}

/// Extra direct cost on a recipe. kind: other, labour, electricity, gas, overhead.
class RecipeExtra {
  String kind;
  String label;
  Decimal amount;
  RecipeExtra({required this.kind, this.label = '', required this.amount});
  RecipeExtra copy() => RecipeExtra(kind: kind, label: label, amount: amount);
}

class Recipe {
  int? id;
  int businessId;
  String name;
  int? categoryId;
  String? imagePath;
  String sizeLabel;

  /// What one batch of this recipe produces, e.g. 2 kg of sauce or 1 pc pizza.
  Decimal outputQty;
  String outputUnit;

  /// Servings / portions in one batch.
  Decimal servings;
  String instructions;
  Decimal? sellingPrice;
  Decimal? targetPct;
  int? parentId;
  int? pizzaFlavourId;
  int? pizzaSizeId;
  bool isSubRecipe;
  List<RecipeItem> items;
  List<RecipePack> packs;
  List<RecipeExtra> extras;
  DateTime? updatedAt;

  Recipe({
    this.id,
    required this.businessId,
    required this.name,
    this.categoryId,
    this.imagePath,
    this.sizeLabel = '',
    Decimal? outputQty,
    this.outputUnit = 'pc',
    Decimal? servings,
    this.instructions = '',
    this.sellingPrice,
    this.targetPct,
    this.parentId,
    this.pizzaFlavourId,
    this.pizzaSizeId,
    this.isSubRecipe = false,
    List<RecipeItem>? items,
    List<RecipePack>? packs,
    List<RecipeExtra>? extras,
    this.updatedAt,
  }) : outputQty = outputQty ?? Decimal.one,
       servings = servings ?? Decimal.one,
       items = items ?? [],
       packs = packs ?? [],
       extras = extras ?? [];

  Recipe copy({bool keepId = true}) => Recipe(
    id: keepId ? id : null,
    businessId: businessId,
    name: name,
    categoryId: categoryId,
    imagePath: imagePath,
    sizeLabel: sizeLabel,
    outputQty: outputQty,
    outputUnit: outputUnit,
    servings: servings,
    instructions: instructions,
    sellingPrice: sellingPrice,
    targetPct: targetPct,
    parentId: parentId,
    pizzaFlavourId: pizzaFlavourId,
    pizzaSizeId: pizzaSizeId,
    isSubRecipe: isSubRecipe,
    items: items.map((e) => e.copy()).toList(),
    packs: packs.map((e) => e.copy()).toList(),
    extras: extras.map((e) => e.copy()).toList(),
    updatedAt: updatedAt,
  );
}

// ---------------------------------------------------------------------------
// Results
// ---------------------------------------------------------------------------

class IngredientCost {
  final Decimal? usableBase; // usable quantity in base unit
  final Decimal? purchaseBase;
  final Decimal? wasteQty; // in purchase unit
  final Decimal? wastePct;
  final Decimal? yieldPct;
  final Decimal? costPerBase; // Rs per g / ml / pc (usable)
  final String? error;
  final String baseUnit;
  const IngredientCost({
    this.usableBase,
    this.purchaseBase,
    this.wasteQty,
    this.wastePct,
    this.yieldPct,
    this.costPerBase,
    this.error,
    required this.baseUnit,
  });
  bool get ok => error == null && costPerBase != null;

  /// Cost per KG or per Litre (null for piece items).
  Decimal? get costPerThousand => costPerBase == null || baseUnit == 'pc' ? null : costPerBase! * Decimal.fromInt(1000);
}

class LineCost {
  final String type; // ingredient | recipe | packaging | extra
  final int? refId;
  final String name;
  final Decimal qty;
  final String unit;
  final Decimal? unitCost; // per base unit (or per piece for packaging)
  final String baseUnit;
  final Decimal? cost;
  final String? warning;
  const LineCost({
    required this.type,
    this.refId,
    required this.name,
    required this.qty,
    required this.unit,
    this.unitCost,
    this.baseUnit = '',
    this.cost,
    this.warning,
  });
}

class RecipeCost {
  final List<LineCost> lines; // ingredients + sub recipes
  final List<LineCost> packLines;
  final List<LineCost> extraLines;
  final Decimal foodCost; // sum of known ingredient + sub-recipe costs
  final Decimal packagingCost;
  final Decimal otherCost;
  final bool complete; // false when any cost is missing
  final List<String> warnings;
  final Decimal? outputBase;
  final String outputBaseUnit;
  final Decimal servings;
  final Decimal? sellingPrice;
  final Decimal? targetPct;

  RecipeCost({
    required this.lines,
    required this.packLines,
    required this.extraLines,
    required this.foodCost,
    required this.packagingCost,
    required this.otherCost,
    required this.complete,
    required this.warnings,
    required this.outputBase,
    required this.outputBaseUnit,
    required this.servings,
    required this.sellingPrice,
    required this.targetPct,
  });

  /// Total direct cost = food cost + packaging + other direct costs.
  Decimal get totalDirect => foodCost + packagingCost + otherCost;

  Decimal? get costPerServing => servings > Decimal.zero ? M.div(totalDirect, servings) : null;

  Decimal? get foodCostPerServing => servings > Decimal.zero ? M.div(foodCost, servings) : null;

  /// Food cost per base unit of output (per g / ml / pc).
  Decimal? get foodCostPerBase => outputBase == null || outputBase! <= Decimal.zero ? null : M.div(foodCost, outputBase!);

  Decimal? get totalCostPerBase => outputBase == null || outputBase! <= Decimal.zero ? null : M.div(totalDirect, outputBase!);

  FoodCostAnalysis get analysis =>
      FoodCostAnalysis.compute(foodCost: foodCost, totalDirect: totalDirect, sellingPrice: sellingPrice, targetPct: targetPct);
}

/// Food Cost % = Food Cost / Selling Price × 100
/// Gross Contribution = Selling Price − Total Direct Cost
/// Suggested Selling Price = Food Cost / Target %
class FoodCostAnalysis {
  final Decimal foodCost;
  final Decimal totalDirect;
  final Decimal? sellingPrice;
  final Decimal? targetPct;
  final Decimal? foodCostPct;
  final Decimal? totalCostPct;
  final Decimal? suggestedPrice;
  final Decimal? grossContribution;
  final Decimal? targetFoodCost; // amount allowed at target %
  final Decimal? costDifference; // actual food cost − target food cost
  final bool overTarget;

  FoodCostAnalysis._({
    required this.foodCost,
    required this.totalDirect,
    this.sellingPrice,
    this.targetPct,
    this.foodCostPct,
    this.totalCostPct,
    this.suggestedPrice,
    this.grossContribution,
    this.targetFoodCost,
    this.costDifference,
    required this.overTarget,
  });

  factory FoodCostAnalysis.compute({required Decimal foodCost, Decimal? totalDirect, Decimal? sellingPrice, Decimal? targetPct}) {
    final td = totalDirect ?? foodCost;
    final hasPrice = sellingPrice != null && sellingPrice > Decimal.zero;
    final hasTarget = targetPct != null && targetPct > Decimal.zero && targetPct < M.hundred;
    final fcPct = hasPrice ? M.pct(foodCost, sellingPrice) : null;
    final tcPct = hasPrice ? M.pct(td, sellingPrice) : null;
    final suggested = hasTarget ? M.div(foodCost * M.hundred, targetPct) : null;
    final gross = hasPrice ? sellingPrice - td : null;
    final targetCost = hasPrice && hasTarget ? M.div(sellingPrice * targetPct, M.hundred) : null;
    final diff = targetCost == null ? null : foodCost - targetCost;
    final over = fcPct != null && hasTarget && fcPct > targetPct;
    return FoodCostAnalysis._(
      foodCost: foodCost,
      totalDirect: td,
      sellingPrice: hasPrice ? sellingPrice : null,
      targetPct: hasTarget ? targetPct : null,
      foodCostPct: fcPct,
      totalCostPct: tcPct,
      suggestedPrice: suggested,
      grossContribution: gross,
      targetFoodCost: targetCost,
      costDifference: diff,
      overTarget: over,
    );
  }
}

class WastageResult {
  final Decimal wasteQty;
  final Decimal wastePct;
  final Decimal yieldPct;
  final Decimal? purchaseUnitCost;
  final Decimal? usableUnitCost;
  final String? error;
  WastageResult({
    required this.wasteQty,
    required this.wastePct,
    required this.yieldPct,
    this.purchaseUnitCost,
    this.usableUnitCost,
    this.error,
  });

  /// Waste = Purchased − Usable; Waste % = Waste / Purchased × 100;
  /// Usable Unit Cost = Total Cost / Usable.
  static WastageResult compute({required Decimal purchased, required Decimal usable, Decimal? totalCost}) {
    String? err;
    if (purchased <= Decimal.zero) err = 'Purchased quantity must be more than zero';
    if (usable < Decimal.zero) err = 'Usable quantity cannot be negative';
    if (usable > purchased) err = 'Usable quantity cannot be more than purchased quantity';
    if (totalCost != null && totalCost < Decimal.zero) err = 'Cost cannot be negative';
    if (err != null) {
      return WastageResult(wasteQty: Decimal.zero, wastePct: Decimal.zero, yieldPct: Decimal.zero, error: err);
    }
    final waste = purchased - usable;
    return WastageResult(
      wasteQty: waste,
      wastePct: M.pct(waste, purchased),
      yieldPct: M.pct(usable, purchased),
      purchaseUnitCost: totalCost == null ? null : M.div(totalCost, purchased),
      usableUnitCost: totalCost == null || usable == Decimal.zero ? null : M.div(totalCost, usable),
      error: usable == Decimal.zero ? 'Nothing is usable, so usable unit cost cannot be calculated' : null,
    );
  }
}

// ---------------------------------------------------------------------------
// Engine
// ---------------------------------------------------------------------------

class CostEngine {
  final Map<int, Ingredient> ingredients;
  final Map<int, Recipe> recipes;
  final Map<int, Packaging> packaging;
  final Decimal defaultTargetPct;
  final Map<int, RecipeCost> _cache = {};

  CostEngine({
    required List<Ingredient> ingredients,
    required List<Recipe> recipes,
    required List<Packaging> packaging,
    Decimal? defaultTargetPct,
  }) : ingredients = {for (final i in ingredients) i.id!: i},
       recipes = {for (final r in recipes) r.id!: r},
       packaging = {for (final p in packaging) p.id!: p},
       defaultTargetPct = defaultTargetPct ?? Decimal.fromInt(35);

  static IngredientCost ingredientCostOf(Ingredient i) {
    String? err;
    final pq = i.purchaseQty;
    final price = i.purchasePrice;
    if (price == null) {
      err = 'Purchase price is missing';
    } else if (price < Decimal.zero) {
      err = 'Purchase price cannot be negative';
    }
    if (pq == null || pq <= Decimal.zero) err ??= 'Purchase quantity must be more than zero';
    final usable = i.usableQty ?? pq;
    if (err == null && usable != null) {
      if (usable <= Decimal.zero) err = 'Usable quantity must be more than zero';
      if (usable > pq!) err = 'Usable quantity cannot be more than purchase quantity';
    }
    final purchaseBase = pq == null ? null : Units.toBase(pq, i.purchaseUnit, i.baseUnit, i.conversions);
    final usableBase = usable == null ? null : Units.toBase(usable, i.purchaseUnit, i.baseUnit, i.conversions);
    if (err == null && (purchaseBase == null || usableBase == null)) {
      err = 'Set how much one ${Units.label(i.purchaseUnit)} holds';
    }
    Decimal? waste, wastePct, yieldPct;
    if (pq != null && usable != null && pq > Decimal.zero && usable <= pq) {
      waste = pq - usable;
      wastePct = M.pct(waste, pq);
      yieldPct = M.pct(usable, pq);
    }
    final cpb = err == null ? M.div(price!, usableBase!) : null;
    return IngredientCost(
      usableBase: usableBase,
      purchaseBase: purchaseBase,
      wasteQty: waste,
      wastePct: wastePct,
      yieldPct: yieldPct,
      costPerBase: cpb,
      error: err,
      baseUnit: i.baseUnit,
    );
  }

  IngredientCost ingredientCost(int id) {
    final i = ingredients[id];
    if (i == null) return const IngredientCost(error: 'Ingredient was deleted', baseUnit: 'g');
    return ingredientCostOf(i);
  }

  static String outputBaseUnitOf(Recipe r) {
    final d = Units.dimOf(r.outputUnit) ?? Dim.count;
    return Units.baseOf(d);
  }

  static Decimal? outputBaseOf(Recipe r) {
    final base = outputBaseUnitOf(r);
    return Units.toBase(r.outputQty, r.outputUnit, base) ?? r.outputQty;
  }

  /// True when adding [subId] as a sub-recipe of [recipeId] would create a loop.
  bool wouldCreateCycle(int? recipeId, int subId) {
    if (recipeId == null) return false;
    if (recipeId == subId) return true;
    return _uses(subId, recipeId, {});
  }

  bool _uses(int fromId, int targetId, Set<int> seen) {
    if (!seen.add(fromId)) return false;
    final r = recipes[fromId];
    if (r == null) return false;
    for (final it in r.items) {
      if (it.type != 'recipe') continue;
      if (it.refId == targetId) return true;
      if (_uses(it.refId, targetId, seen)) return true;
    }
    return false;
  }

  /// Recipes that use [ingredientId] directly or through a sub-recipe.
  Set<int> recipesUsingIngredient(int ingredientId) {
    final out = <int>{};
    for (final r in recipes.values) {
      if (_containsIngredient(r.id!, ingredientId, {})) out.add(r.id!);
    }
    return out;
  }

  Set<int> recipesUsingPackaging(int packagingId) => {
    for (final r in recipes.values)
      if (r.packs.any((p) => p.packagingId == packagingId)) r.id!,
  };

  Set<int> recipesUsingRecipe(int subId) {
    final out = <int>{};
    for (final r in recipes.values) {
      if (r.id != subId && _uses(r.id!, subId, {})) out.add(r.id!);
    }
    return out;
  }

  bool _containsIngredient(int recipeId, int ingId, Set<int> seen) {
    if (!seen.add(recipeId)) return false;
    final r = recipes[recipeId];
    if (r == null) return false;
    for (final it in r.items) {
      if (it.type == 'ingredient' && it.refId == ingId) return true;
      if (it.type == 'recipe' && _containsIngredient(it.refId, ingId, seen)) return true;
    }
    return false;
  }

  RecipeCost recipeCost(int id) {
    final cached = _cache[id];
    if (cached != null) return cached;
    final r = recipes[id];
    if (r == null) throw StateError('Recipe $id not found');
    final c = costOf(r);
    _cache[id] = c;
    return c;
  }

  /// Costs a recipe (saved or still being edited).
  RecipeCost costOf(Recipe r, {Set<int>? visiting}) {
    final stack = visiting ?? <int>{};
    if (r.id != null) stack.add(r.id!);
    final lines = <LineCost>[];
    final warnings = <String>[];
    var food = Decimal.zero;
    var complete = true;

    for (final it in r.items) {
      if (it.qty <= Decimal.zero) {
        complete = false;
        final w = 'Quantity must be more than zero';
        warnings.add(w);
        lines.add(LineCost(type: it.type, refId: it.refId, name: _itemName(it), qty: it.qty, unit: it.unit, warning: w));
        continue;
      }
      if (it.type == 'ingredient') {
        final ing = ingredients[it.refId];
        if (ing == null) {
          complete = false;
          const w = 'Ingredient was deleted';
          warnings.add(w);
          lines.add(LineCost(type: 'ingredient', refId: it.refId, name: '(deleted)', qty: it.qty, unit: it.unit, warning: w));
          continue;
        }
        final ic = ingredientCostOf(ing);
        final base = Units.toBase(it.qty, it.unit, ing.baseUnit, ing.conversions);
        String? w;
        if (!ic.ok) {
          w = ic.error;
        } else if (base == null) {
          w = 'Cannot convert ${Units.label(it.unit)} for ${ing.name}';
        }
        if (w != null) {
          complete = false;
          warnings.add('${ing.name}: $w');
          lines.add(
            LineCost(
              type: 'ingredient',
              refId: ing.id,
              name: ing.name,
              qty: it.qty,
              unit: it.unit,
              unitCost: ic.costPerBase,
              baseUnit: ing.baseUnit,
              warning: w,
            ),
          );
          continue;
        }
        final cost = base! * ic.costPerBase!;
        food += cost;
        lines.add(
          LineCost(
            type: 'ingredient',
            refId: ing.id,
            name: ing.name,
            qty: it.qty,
            unit: it.unit,
            unitCost: ic.costPerBase,
            baseUnit: ing.baseUnit,
            cost: cost,
          ),
        );
      } else {
        final sub = recipes[it.refId];
        if (sub == null) {
          complete = false;
          const w = 'Sub-recipe was deleted';
          warnings.add(w);
          lines.add(LineCost(type: 'recipe', refId: it.refId, name: '(deleted)', qty: it.qty, unit: it.unit, warning: w));
          continue;
        }
        if (stack.contains(sub.id)) {
          complete = false;
          final w = 'Circular recipe: ${sub.name} uses this recipe';
          warnings.add(w);
          lines.add(LineCost(type: 'recipe', refId: sub.id, name: sub.name, qty: it.qty, unit: it.unit, warning: w));
          continue;
        }
        final sc = _cache[sub.id] ?? costOf(sub, visiting: {...stack});
        final subBaseUnit = outputBaseUnitOf(sub);
        final perBase = sc.foodCostPerBase;
        final base = Units.toBase(it.qty, it.unit, subBaseUnit);
        String? w;
        if (perBase == null) {
          w = 'Output quantity of ${sub.name} is missing';
        } else if (base == null) {
          w = 'Cannot convert ${Units.label(it.unit)} for ${sub.name}';
        }
        if (w != null) {
          complete = false;
          warnings.add('${sub.name}: $w');
          lines.add(LineCost(type: 'recipe', refId: sub.id, name: sub.name, qty: it.qty, unit: it.unit, baseUnit: subBaseUnit, warning: w));
          continue;
        }
        final cost = base! * perBase!;
        food += cost;
        String? subWarn;
        if (!sc.complete) {
          complete = false;
          subWarn = '${sub.name} has missing costs';
          warnings.add(subWarn);
          warnings.addAll(sc.warnings.map((w) => '${sub.name} → $w'));
        }
        lines.add(
          LineCost(
            type: 'recipe',
            refId: sub.id,
            name: sub.name,
            qty: it.qty,
            unit: it.unit,
            unitCost: perBase,
            baseUnit: subBaseUnit,
            cost: cost,
            warning: subWarn,
          ),
        );
      }
    }

    final packLines = <LineCost>[];
    var pack = Decimal.zero;
    for (final p in r.packs) {
      final pk = packaging[p.packagingId];
      final uc = pk?.unitCost;
      if (pk == null || uc == null || p.qty <= Decimal.zero) {
        complete = false;
        final w = pk == null
            ? 'Packaging was deleted'
            : uc == null
            ? 'Price of ${pk.name} is missing'
            : 'Quantity must be more than zero';
        warnings.add(w);
        packLines.add(
          LineCost(
            type: 'packaging',
            refId: p.packagingId,
            name: pk?.name ?? '(deleted)',
            qty: p.qty,
            unit: 'pc',
            unitCost: uc,
            warning: w,
          ),
        );
        continue;
      }
      final cost = uc * p.qty;
      pack += cost;
      packLines.add(
        LineCost(type: 'packaging', refId: pk.id, name: pk.name, qty: p.qty, unit: 'pc', unitCost: uc, baseUnit: 'pc', cost: cost),
      );
    }

    final extraLines = <LineCost>[];
    var other = Decimal.zero;
    for (final e in r.extras) {
      if (e.amount < Decimal.zero) {
        complete = false;
        const w = 'Cost cannot be negative';
        warnings.add(w);
        extraLines.add(LineCost(type: 'extra', name: e.label.isEmpty ? e.kind : e.label, qty: Decimal.one, unit: e.kind, warning: w));
        continue;
      }
      other += e.amount;
      extraLines.add(LineCost(type: 'extra', name: e.label.isEmpty ? e.kind : e.label, qty: Decimal.one, unit: e.kind, cost: e.amount));
    }

    if (r.items.isEmpty) {
      complete = false;
      warnings.add('No ingredients added yet');
    }
    final outBase = r.outputQty > Decimal.zero ? outputBaseOf(r) : null;
    if (outBase == null) {
      complete = false;
      warnings.add('Output quantity must be more than zero');
    }
    if (r.servings <= Decimal.zero) {
      complete = false;
      warnings.add('Servings must be more than zero');
    }
    return RecipeCost(
      lines: lines,
      packLines: packLines,
      extraLines: extraLines,
      foodCost: food,
      packagingCost: pack,
      otherCost: other,
      complete: complete,
      warnings: warnings,
      outputBase: outBase,
      outputBaseUnit: outputBaseUnitOf(r),
      servings: r.servings,
      sellingPrice: r.sellingPrice,
      targetPct: r.targetPct ?? defaultTargetPct,
    );
  }

  String _itemName(RecipeItem it) =>
      it.type == 'ingredient' ? (ingredients[it.refId]?.name ?? '(deleted)') : (recipes[it.refId]?.name ?? '(deleted)');

  /// Batch scaling: returns a copy of [r] whose output is [newOutputQty] in
  /// [newOutputUnit] (same dimension) with every quantity scaled.
  static Recipe scale(Recipe r, Decimal newOutputQty, {String? newOutputUnit}) {
    final unit = newOutputUnit ?? r.outputUnit;
    final oldBase = outputBaseOf(r);
    final newBase = Units.toBase(newOutputQty, unit, outputBaseUnitOf(r)) ?? (unit == r.outputUnit ? newOutputQty : null);
    if (oldBase == null || newBase == null || oldBase <= Decimal.zero) {
      throw ArgumentError('Batch quantities must be more than zero and in the same kind of unit');
    }
    final factor = M.div(newBase, oldBase)!;
    final out = r.copy(keepId: false);
    out.outputQty = newOutputQty;
    out.outputUnit = unit;
    out.servings = (r.servings * factor).round(scale: 4);
    for (final it in out.items) {
      it.qty = (it.qty * factor).round(scale: 6);
    }
    for (final p in out.packs) {
      p.qty = (p.qty * factor).round(scale: 6);
    }
    for (final e in out.extras) {
      e.amount = (e.amount * factor).round(scale: 6);
    }
    return out;
  }

  static Decimal? batchFactor(Recipe r, Decimal newOutputQty, String unit) {
    final oldBase = outputBaseOf(r);
    final newBase = Units.toBase(newOutputQty, unit, outputBaseUnitOf(r));
    if (oldBase == null || newBase == null) return null;
    return M.div(newBase, oldBase);
  }
}

/// Before / after comparison for one recipe when a price changes.
class ImpactRow {
  final int recipeId;
  final String recipeName;
  final Decimal oldCost;
  final Decimal newCost;
  final Decimal? sellingPrice;
  final Decimal? targetPct;
  ImpactRow(this.recipeId, this.recipeName, this.oldCost, this.newCost, this.sellingPrice, this.targetPct);
  Decimal get change => newCost - oldCost;
  Decimal? get oldPct => sellingPrice == null || sellingPrice! <= Decimal.zero ? null : M.pct(oldCost, sellingPrice!);
  Decimal? get newPct => sellingPrice == null || sellingPrice! <= Decimal.zero ? null : M.pct(newCost, sellingPrice!);
  bool get overTarget => newPct != null && targetPct != null && newPct! > targetPct!;
}

class PriceImpact {
  /// Compares food cost of every affected recipe between two engines
  /// (before and after a price change).
  static List<ImpactRow> compare(CostEngine before, CostEngine after, Set<int> recipeIds) {
    final out = <ImpactRow>[];
    for (final id in recipeIds) {
      final r = after.recipes[id];
      if (r == null) continue;
      final o = before.recipeCost(id);
      final n = after.recipeCost(id);
      out.add(ImpactRow(id, r.name, o.foodCost, n.foodCost, r.sellingPrice, n.targetPct));
    }
    out.sort((a, b) => b.change.compareTo(a.change));
    return out;
  }
}
