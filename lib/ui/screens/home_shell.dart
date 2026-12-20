import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/strings.dart';
import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'backup_screen.dart';
import 'batch_screen.dart';
import 'dashboard_screen.dart';
import 'food_cost_calc_screen.dart';
import 'ingredients_screen.dart';
import 'packaging_screen.dart';
import 'pizza_screen.dart';
import 'price_impact_screen.dart';
import 'quick_cost_screen.dart';
import 'recipes_screen.dart';
import 'reports_screen.dart';
import 'settings_screen.dart';
import 'wastage_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  static HomeShellState? of(BuildContext c) => c.findAncestorStateOfType<HomeShellState>();
  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> {
  int tab = 0;
  void go(int i) => setState(() => tab = i);

  void open(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final pages = [
      const DashboardScreen(),
      const RecipesScreen(),
      const IngredientsScreen(),
      const ReportsScreen(),
      const SettingsScreen(),
    ];
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) go(0);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const BrandTitle(),
          toolbarHeight: 64,
          actions: [
            IconButton(
              tooltip: t('Switch business'),
              icon: const Icon(Icons.storefront_outlined),
              onPressed: () => _switchBusiness(context, s),
            ),
          ],
        ),
        drawer: _drawer(context, s),
        body: IndexedStack(index: tab, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: go,
          height: 66,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded),
              label: t('Dashboard'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.restaurant_outlined),
              selectedIcon: const Icon(Icons.restaurant),
              label: t('Recipes'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.inventory_2_outlined),
              selectedIcon: const Icon(Icons.inventory_2),
              label: t('Ingredients'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.bar_chart_outlined),
              selectedIcon: const Icon(Icons.bar_chart_rounded),
              label: t('Reports'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings),
              label: t('Settings'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _switchBusiness(BuildContext context, AppState s) async {
    final id = await showModalBottomSheet<int>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(t('Switch business'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            for (final b in s.businesses)
              ListTile(
                leading: Icon(Icons.storefront, color: b.id == s.business?.id ? ZColors.orange : null),
                title: Text(b.name),
                trailing: b.id == s.business?.id ? const Icon(Icons.check_circle, color: ZColors.orange) : null,
                onTap: () => Navigator.pop(c, b.id),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (id != null) await s.switchBusiness(id);
  }

  Widget _drawer(BuildContext context, AppState s) {
    Widget item(IconData i, String label, VoidCallback onTap) => ListTile(
      leading: Icon(i, color: ZColors.orange),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      onTap: () {
        Navigator.pop(context);
        onTap();
      },
    );
    return Drawer(
      child: SafeArea(
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BrandTitle(),
                  const SizedBox(height: 12),
                  Text(s.business?.name ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  Text(t('Powered by Zahi Tech'), style: TextStyle(color: context.dim, fontSize: 12)),
                ],
              ),
            ),
            const Divider(),
            item(Icons.home_outlined, t('Dashboard'), () => go(0)),
            item(Icons.calculate, t('Quick Cost Calculator'), () => open(context, const QuickCostListScreen())),
            item(Icons.inventory_2_outlined, t('Ingredients'), () => go(2)),
            item(Icons.restaurant_outlined, t('Recipe Costing'), () => go(1)),
            item(Icons.blender_outlined, t('Batch Calculator'), () => open(context, const BatchScreen())),
            item(Icons.local_pizza_outlined, t('Pizza Costing'), () => open(context, const PizzaScreen())),
            item(Icons.delete_sweep_outlined, t('Wastage & Yield'), () => open(context, const WastageScreen())),
            item(Icons.takeout_dining_outlined, t('Packaging'), () => open(context, const PackagingScreen())),
            item(Icons.calculate_outlined, t('Food Cost Calculator'), () => open(context, const FoodCostCalcScreen())),
            item(Icons.trending_up, t('Price Impact'), () => open(context, const PriceImpactScreen())),
            item(Icons.bar_chart_rounded, t('Reports'), () => go(3)),
            item(Icons.cloud_upload_outlined, t('Backup & Restore'), () => open(context, const BackupScreen())),
            item(Icons.settings_outlined, t('Settings'), () => go(4)),
            const Divider(),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Zahi Tech • 0301-8820444', style: TextStyle(color: context.dim, fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}
