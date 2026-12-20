import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zahi_food_coster/core/costing.dart';
import 'package:zahi_food_coster/core/money.dart';
import 'package:zahi_food_coster/core/units.dart';

Decimal d(String s) => Decimal.parse(s);

Ingredient ing(
  int id,
  String name, {
  String base = 'g',
  String qty = '5',
  String unit = 'kg',
  String? price = '4500',
  String? usable,
  Map<String, Decimal>? conv,
}) => Ingredient(
  id: id,
  businessId: 1,
  name: name,
  baseUnit: base,
  purchaseQty: d(qty),
  purchaseUnit: unit,
  purchasePrice: price == null ? null : d(price),
  usableQty: usable == null ? null : d(usable),
  conversions: conv,
);

void main() {
  group('Unit conversion', () {
    test('kg to g, litre to ml, dozen to pc', () {
      expect(Units.toBase(d('2.5'), 'kg', 'g'), d('2500'));
      expect(Units.toBase(d('1.5'), 'l', 'ml'), d('1500'));
      expect(Units.toBase(d('2'), 'dozen', 'pc'), d('24'));
    });
    test('incompatible units return null, not zero', () {
      expect(Units.toBase(d('1'), 'kg', 'ml'), isNull);
      expect(Units.toBase(d('1'), 'packet', 'g'), isNull);
    });
    test('packet uses item-specific size', () {
      expect(Units.toBase(d('3'), 'packet', 'g', {'packet': d('400')}), d('1200'));
    });
  });

  group('Ingredient cost', () {
    test('Mozzarella 5 kg for Rs 4500 = Rs 900/kg, Rs 0.90/g', () {
      final c = CostEngine.ingredientCostOf(ing(1, 'Mozzarella'));
      expect(c.ok, isTrue);
      expect(c.costPerBase, d('0.9'));
      expect(c.costPerThousand, d('900'));
    });
    test('litre item gives cost per ml', () {
      final c = CostEngine.ingredientCostOf(ing(2, 'Oil', base: 'ml', qty: '5', unit: 'l', price: '5200'));
      expect(c.costPerBase, d('1.04'));
    });
    test('yield: 10 kg chicken, 8 kg usable, Rs 3300', () {
      final c = CostEngine.ingredientCostOf(ing(3, 'Chicken', qty: '10', price: '3300', usable: '8'));
      expect(c.wasteQty, d('2'));
      expect(c.wastePct, d('20'));
      expect(c.yieldPct, d('80'));
      expect(c.costPerBase, d('0.4125')); // 3300 / 8000 g
    });
    test('missing price is an error, never zero', () {
      final c = CostEngine.ingredientCostOf(ing(4, 'X', price: null));
      expect(c.ok, isFalse);
      expect(c.costPerBase, isNull);
      expect(c.error, contains('price'));
    });
    test('zero / negative quantity and usable > purchase are rejected', () {
      expect(CostEngine.ingredientCostOf(ing(5, 'X', qty: '0')).ok, isFalse);
      expect(CostEngine.ingredientCostOf(ing(5, 'X', qty: '-2')).ok, isFalse);
      expect(CostEngine.ingredientCostOf(ing(5, 'X', usable: '6')).ok, isFalse);
      expect(CostEngine.ingredientCostOf(ing(5, 'X', price: '-1')).ok, isFalse);
    });
    test('packet without size asks for conversion', () {
      final c = CostEngine.ingredientCostOf(ing(6, 'Sauce pack', qty: '2', unit: 'packet', price: '600'));
      expect(c.ok, isFalse);
      final c2 = CostEngine.ingredientCostOf(ing(6, 'Sauce pack', qty: '2', unit: 'packet', price: '600', conv: {'packet': d('500')}));
      expect(c2.costPerBase, d('0.6'));
    });
  });

  CostEngine buildEngine({String cheesePrice = '4500'}) {
    final ings = [
      ing(1, 'Flour', qty: '25', price: '4200'),
      ing(2, 'Mozzarella', price: cheesePrice),
      ing(3, 'Chicken', qty: '10', price: '3300', usable: '8'),
      ing(4, 'Tomato paste', qty: '2', price: '800'),
      ing(5, 'Oil', base: 'ml', qty: '5', unit: 'l', price: '5200'),
    ];
    final sauce = Recipe(
      id: 10,
      businessId: 1,
      name: 'Pizza Sauce',
      outputQty: d('2'),
      outputUnit: 'kg',
      isSubRecipe: true,
      items: [
        RecipeItem(type: 'ingredient', refId: 4, qty: d('2'), unit: 'kg'),
        RecipeItem(type: 'ingredient', refId: 5, qty: d('100'), unit: 'ml'),
      ],
    );
    final pizza = Recipe(
      id: 11,
      businessId: 1,
      name: 'Chicken Pizza',
      outputQty: d('1'),
      outputUnit: 'pc',
      sellingPrice: d('950'),
      targetPct: d('35'),
      items: [
        RecipeItem(type: 'ingredient', refId: 1, qty: d('350'), unit: 'g'),
        RecipeItem(type: 'ingredient', refId: 2, qty: d('100'), unit: 'g'),
        RecipeItem(type: 'ingredient', refId: 3, qty: d('80'), unit: 'g'),
        RecipeItem(type: 'recipe', refId: 10, qty: d('45'), unit: 'g'),
      ],
      packs: [RecipePack(packagingId: 20, qty: d('1'))],
      extras: [RecipeExtra(kind: 'gas', amount: d('10'))],
    );
    return CostEngine(
      ingredients: ings,
      recipes: [sauce, pizza],
      packaging: [Packaging(id: 20, businessId: 1, name: 'Pizza Box', purchaseQty: d('100'), purchasePrice: d('3500'))],
    );
  }

  group('Recipe costing', () {
    test('sub-recipe cost per gram', () {
      final e = buildEngine();
      final s = e.recipeCost(10);
      // 800 + 100ml*1.04 = 904 for 2000 g
      expect(s.foodCost, d('904'));
      expect(s.foodCostPerBase, d('0.452'));
    });
    test('recipe total, packaging, extras, food cost %, gross contribution', () {
      final e = buildEngine();
      final c = e.recipeCost(11);
      // flour 350*0.168=58.8, cheese 100*0.9=90, chicken 80*0.4125=33, sauce 45*0.452=20.34
      expect(c.foodCost, d('202.14'));
      expect(c.packagingCost, d('35'));
      expect(c.otherCost, d('10'));
      expect(c.totalDirect, d('247.14'));
      expect(c.complete, isTrue);
      final a = c.analysis;
      expect(M.round(a.foodCostPct!), d('21.28'));
      expect(a.grossContribution, d('702.86')); // 950 - total direct
      expect(M.round(a.suggestedPrice!), d('577.54')); // 202.14 / 35%
      expect(a.overTarget, isFalse);
    });
    test('nested recipe updates when sub ingredient price changes', () {
      final before = buildEngine();
      final after = CostEngine(
        ingredients: [...before.ingredients.values.map((i) => i.copy())]..firstWhere((i) => i.id == 4).purchasePrice = d('1000'),
        recipes: before.recipes.values.toList(),
        packaging: before.packaging.values.toList(),
      );
      expect(after.recipeCost(10).foodCost, d('1104'));
      expect(after.recipeCost(11).foodCost, d('206.64')); // sauce 0.552*45=24.84
      final affected = after.recipesUsingIngredient(4);
      expect(affected, {10, 11});
      final rows = PriceImpact.compare(before, after, affected);
      final pizzaRow = rows.firstWhere((r) => r.recipeId == 11);
      expect(pizzaRow.change, d('4.5'));
    });
    test('circular sub-recipes are detected', () {
      final e = buildEngine();
      expect(e.wouldCreateCycle(10, 11), isTrue); // pizza uses sauce, so sauce cannot use pizza
      expect(e.wouldCreateCycle(11, 11), isTrue);
      expect(e.wouldCreateCycle(11, 10), isFalse);
      // a cycle that slipped into data is reported, not looped forever
      e.recipes[10]!.items.add(RecipeItem(type: 'recipe', refId: 11, qty: d('1'), unit: 'pc'));
      final c = e.costOf(e.recipes[11]!);
      expect(c.complete, isFalse);
      expect(c.warnings.join(), contains('Circular'));
    });
    test('missing ingredient price marks recipe incomplete with warning', () {
      final e = buildEngine();
      e.ingredients[2]!.purchasePrice = null;
      final c = e.costOf(e.recipes[11]!);
      expect(c.complete, isFalse);
      expect(c.warnings.any((w) => w.contains('Mozzarella')), isTrue);
      expect(c.lines.firstWhere((l) => l.refId == 2).cost, isNull);
    });
    test('zero selling price does not divide by zero', () {
      final a = FoodCostAnalysis.compute(foodCost: d('100'), sellingPrice: Decimal.zero, targetPct: d('30'));
      expect(a.foodCostPct, isNull);
      expect(a.grossContribution, isNull);
      expect(M.round(a.suggestedPrice!), d('333.33'));
    });
    test('over target warning', () {
      final a = FoodCostAnalysis.compute(foodCost: d('400'), sellingPrice: d('950'), targetPct: d('35'));
      expect(a.overTarget, isTrue);
      expect(M.round(a.foodCostPct!), d('42.11'));
      expect(M.round(a.costDifference!), d('67.5')); // 400 - 332.5
    });
  });

  group('Batch scaling', () {
    test('2 kg sauce scaled to 5 kg', () {
      final e = buildEngine();
      final scaled = CostEngine.scale(e.recipes[10]!, d('5'));
      expect(scaled.items[0].qty, d('5'));
      expect(scaled.items[1].qty, d('250'));
      final c = e.costOf(scaled);
      expect(c.foodCost, d('2260'));
      expect(c.foodCostPerBase, d('0.452')); // per gram stays the same
    });
    test('scaling into grams of a kg batch', () {
      final e = buildEngine();
      final s = CostEngine.scale(e.recipes[10]!, d('500'), newOutputUnit: 'g');
      expect(s.items[0].qty, d('0.5'));
    });
    test('invalid batch quantity throws', () {
      final e = buildEngine();
      expect(() => CostEngine.scale(e.recipes[10]!, d('5'), newOutputUnit: 'l'), throwsArgumentError);
    });
  });

  group('Wastage', () {
    test('10 kg purchased, 8 kg usable', () {
      final w = WastageResult.compute(purchased: d('10'), usable: d('8'), totalCost: d('3300'));
      expect(w.wasteQty, d('2'));
      expect(w.wastePct, d('20'));
      expect(w.usableUnitCost, d('412.5'));
      expect(w.purchaseUnitCost, d('330'));
    });
    test('usable more than purchased is an error', () {
      expect(WastageResult.compute(purchased: d('10'), usable: d('12')).error, isNotNull);
    });
  });

  group('Packaging', () {
    test('unit cost per piece', () {
      expect(Packaging(id: 1, businessId: 1, name: 'Box', purchaseQty: d('100'), purchasePrice: d('3500')).unitCost, d('35'));
      expect(Packaging(id: 1, businessId: 1, name: 'Box', purchaseQty: d('0'), purchasePrice: d('3500')).unitCost, isNull);
    });
  });

  group('Pizza sizes', () {
    test('each size costs independently', () {
      final e = buildEngine();
      Recipe size(int id, String dough, String cheese, String price) => Recipe(
        id: id,
        businessId: 1,
        name: 'Pizza $id',
        sellingPrice: d(price),
        items: [
          RecipeItem(type: 'ingredient', refId: 1, qty: d(dough), unit: 'g'),
          RecipeItem(type: 'ingredient', refId: 2, qty: d(cheese), unit: 'g'),
        ],
      );
      final s = e.costOf(size(31, '170', '60', '550'));
      final m = e.costOf(size(32, '350', '100', '950'));
      final l = e.costOf(size(33, '550', '150', '1350'));
      expect(s.foodCost, d('82.56'));
      expect(m.foodCost, d('148.8'));
      expect(l.foodCost, d('227.4'));
    });
  });

  group('Money formatting', () {
    test('rupees with grouping', () {
      expect(M.rs(d('86420')), 'Rs. 86,420.00');
      expect(M.rs(d('-5.5')), 'Rs. -5.50');
      expect(M.unitRs(d('0.168')), 'Rs. 0.1680');
    });
    test('decimal math has no float error', () {
      expect(d('0.1') + d('0.2'), d('0.3'));
    });
  });
}
