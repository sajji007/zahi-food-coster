import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zahi_food_coster/core/costing.dart';
import 'package:zahi_food_coster/data/db.dart';
import 'package:zahi_food_coster/data/repo.dart';
import 'package:zahi_food_coster/main.dart';
import 'package:zahi_food_coster/ui/app_state.dart';
import 'package:zahi_food_coster/ui/screens/recipe_editor_screen.dart';
import 'package:zahi_food_coster/ui/screens/pizza_screen.dart';
import 'package:zahi_food_coster/ui/screens/quick_cost_screen.dart';
import 'package:zahi_food_coster/ui/theme.dart';

void main() {
  sqfliteFfiInit();

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('app starts, shows dashboard with real data and opens main screens', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.6;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    late AppState state;
    await t.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('zfcw');
      final db = await AppDb.open(path: '${dir.path}/w.db', factory: databaseFactoryFfiNoIsolate);
      final repo = Repo(db);
      state = AppState(repo, await SharedPreferences.getInstance());
      await state.init();
      await repo.saveIngredient(
        Ingredient(
          businessId: state.bid,
          name: 'Mozzarella',
          purchaseQty: Decimal.fromInt(5),
          purchaseUnit: 'kg',
          purchasePrice: Decimal.fromInt(4500),
        ),
      );
    });
    await t.pumpWidget(ChangeNotifierProvider.value(value: state, child: const ZahiFoodCosterApp()));
    await settle(t);
    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('Total Ingredients'), findsOneWidget);
    expect(find.text('Lounge Food Café'), findsWidgets);

    await t.tap(find.text('Ingredients').last);
    await settle(t);
    expect(find.text('Mozzarella'), findsOneWidget);
    expect(find.textContaining('900.00 / kg'), findsOneWidget);

    await t.tap(find.text('Recipes').last);
    await settle(t);
    expect(find.text('New Recipe'), findsOneWidget);

    await t.tap(find.text('Reports').last);
    await settle(t);
    expect(find.text('Total Selling Value'), findsOneWidget);

    await t.tap(find.text('Settings').last);
    await settle(t);
    expect(find.text('Target Food Cost %'), findsOneWidget);

    // Urdu switches direction to right-to-left
    await t.runAsync(() => state.setLang('ur'));
    await settle(t);
    expect(find.text('سیٹنگز'), findsWidgets);
    expect(Directionality.of(t.element(find.text('سیٹنگز').first)), TextDirection.rtl);
  });

  testWidgets('recipe editor shows live costing from saved data', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.6;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    late AppState state;
    late int rid;
    await t.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('zfcr');
      final db = await AppDb.open(path: '${dir.path}/r.db', factory: databaseFactoryFfiNoIsolate);
      final repo = Repo(db);
      state = AppState(repo, await SharedPreferences.getInstance());
      await state.init();
      final cheese = await repo.saveIngredient(
        Ingredient(
          businessId: state.bid,
          name: 'Mozzarella',
          purchaseQty: Decimal.fromInt(5),
          purchaseUnit: 'kg',
          purchasePrice: Decimal.fromInt(4500),
        ),
      );
      rid = await repo.saveRecipe(
        Recipe(
          businessId: state.bid,
          name: 'Chicken Pizza',
          sellingPrice: Decimal.fromInt(950),
          items: [RecipeItem(type: 'ingredient', refId: cheese, qty: Decimal.fromInt(100), unit: 'g')],
        ),
      );
      await repo.createPizzaFlavour(state.bid, 'Fajita');
    });
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          theme: ZTheme.dark(),
          home: RecipeEditorScreen(recipeId: rid),
        ),
      ),
    );
    await settle(t);
    expect(find.text('Chicken Pizza'), findsWidgets);
    expect(find.text('Rs. 90.00'), findsWidgets); // line cost and total food cost
    expect(find.text('9.47%'), findsOneWidget); // 90 / 950
    expect(find.text('Rs. 860.00'), findsOneWidget); // gross contribution
    await t.tap(find.text('Analysis'));
    await settle(t);
    expect(find.text('Suggested Selling Price'), findsOneWidget);

    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(theme: ZTheme.dark(), home: const PizzaScreen()),
      ),
    );
    await settle(t);
    expect(find.text('Fajita'), findsOneWidget);
    expect(find.textContaining('Medium'), findsWidgets);
  });

  testWidgets('quick cost calculator adds rows, totals and saves', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.6;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    late AppState state;
    await t.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('zfcqw');
      final db = await AppDb.open(path: '${dir.path}/q.db', factory: databaseFactoryFfiNoIsolate);
      state = AppState(Repo(db), await SharedPreferences.getInstance());
      await state.init();
    });
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(theme: ZTheme.dark(), home: const QuickCostEditorScreen()),
      ),
    );
    await settle(t);
    Finder k(String key) => find.byKey(Key(key));
    expect(k('qc_row_name_1'), findsOneWidget);
    expect(k('qc_row_name_2'), findsNothing); // starts with 2 rows
    await t.enterText(k('qc_name'), 'Zinger Burger');
    await t.enterText(k('qc_row_name_0'), 'Chicken');
    await t.enterText(k('qc_row_amt_0'), '95.5');
    await t.enterText(k('qc_row_name_1'), 'Bun');
    await t.enterText(k('qc_row_amt_1'), '25');
    await t.tap(find.text('Add row'));
    await settle(t);
    await t.enterText(k('qc_row_name_2'), 'Sauce');
    await t.enterText(k('qc_row_amt_2'), '12.25');
    await t.ensureVisible(k('qc_price'));
    await t.enterText(k('qc_price'), '450');
    await t.pump();
    expect(find.text('Rs. 132.75'), findsWidgets);
    expect(find.text('29.50%'), findsOneWidget);
    await t.ensureVisible(find.text('Save'));
    await t.tap(find.text('Save'));
    await settle(t);
    final saved = await t.runAsync(() => state.repo.quickCosts(state.bid));
    expect(saved!.single.name, 'Zinger Burger');
    expect(saved.single.total.toString(), '132.75');
  });
}
