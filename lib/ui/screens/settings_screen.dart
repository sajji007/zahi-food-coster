import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/money.dart';
import '../../data/repo.dart';
import '../../l10n/strings.dart';
import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/loader.dart';
import 'backup_screen.dart';
import 'packaging_screen.dart';
import 'pizza_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Loader<(String?, String?)>(
      load: (s) async => (await s.repo.setting(s.bid, 'target_pct'), await s.repo.setting(s.bid, 'branding')),
      builder: (context, d) {
        final (target, branding) = d;
        final b = s.business!;
        void open(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 30),
          children: [
            PageHeader(icon: Icons.settings_outlined, title: t('Settings'), subtitle: 'Business, units, sizes and preferences'),
            SectionTitle(t('Business')),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.storefront, color: ZColors.orange),
                    title: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(
                      [b.owner, b.phone, b.address].where((x) => x.isNotEmpty).join(' • ').ifEmpty('Tap to add owner, phone, address'),
                    ),
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: () => _editBusiness(context, b),
                  ),
                  ListTile(
                    leading: const Icon(Icons.swap_horiz, color: ZColors.orange),
                    title: Text(t('Businesses')),
                    subtitle: Text('${s.businesses.length} business profile(s). Data never mixes.'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(const BusinessesScreen()),
                  ),
                ],
              ),
            ),
            SectionTitle('Costing'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.track_changes, color: ZColors.orange),
                    title: Text(t('Target Food Cost %')),
                    subtitle: const Text('Default for recipes without their own target'),
                    trailing: Text('${target ?? '35'}%', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    onTap: () async {
                      final v = await askText(context, t('Target Food Cost %'), initial: target ?? '35', label: '%');
                      final dv = M.tryParse(v);
                      if (dv == null || dv <= M.zero || dv >= M.hundred) return;
                      await s.repo.setSetting(s.bid, 'target_pct', dv.toString());
                      s.changed();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.local_pizza_outlined, color: ZColors.orange),
                    title: Text(t('Pizza sizes')),
                    subtitle: const Text('Inches and default dough weight'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(const PizzaScreen()),
                  ),
                  ListTile(
                    leading: const Icon(Icons.takeout_dining_outlined, color: ZColors.orange),
                    title: Text(t('Packaging')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(const PackagingScreen()),
                  ),
                  ListTile(
                    leading: const Icon(Icons.category_outlined, color: ZColors.orange),
                    title: Text(t('Categories')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(const CategoriesScreen()),
                  ),
                ],
              ),
            ),
            SectionTitle('App'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.language, color: ZColors.orange),
                    title: Text(t('Language')),
                    trailing: SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'en', label: Text('English')),
                        ButtonSegment(value: 'ur', label: Text('اردو')),
                      ],
                      selected: {s.lang},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) => s.setLang(v.first),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.dark_mode_outlined, color: ZColors.orange),
                    title: Text(t('Theme')),
                    trailing: SegmentedButton<ThemeMode>(
                      segments: [
                        ButtonSegment(value: ThemeMode.dark, label: Text(t('Dark'))),
                        ButtonSegment(value: ThemeMode.light, label: Text(t('Light'))),
                      ],
                      selected: {s.themeMode},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) => s.setTheme(v.first),
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.verified_outlined, color: ZColors.orange),
                    title: Text(t('Branding on bills / reports')),
                    subtitle: const Text('Zahi Tech 0301-8820444 on PDF reports'),
                    value: branding != '0',
                    onChanged: (v) async {
                      await s.repo.setSetting(s.bid, 'branding', v ? '1' : '0');
                      s.changed();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.cloud_sync_outlined, color: ZColors.orange),
                    title: Text(t('Backup & Restore')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(const BackupScreen()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Center(child: BrandTitle()),
            const SizedBox(height: 4),
            Center(
              child: Text('Version 1.0.0 • Zahi Tech • 0301-8820444', style: TextStyle(color: context.dim, fontSize: 12)),
            ),
          ],
        );
      },
    );
  }

  static Future<void> _editBusiness(BuildContext context, Business b) async {
    final s = context.read<AppState>();
    final name = TextEditingController(text: b.name);
    final owner = TextEditingController(text: b.owner);
    final phone = TextEditingController(text: b.phone);
    final address = TextEditingController(text: b.address);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Business profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: InputDecoration(labelText: '${t('Name')} *'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: owner,
                decoration: const InputDecoration(labelText: 'Owner'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: address,
                decoration: const InputDecoration(labelText: 'Address'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t('Save'))),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    await s.repo.updateBusiness(b.id, name: name.text, owner: owner.text.trim(), phone: phone.text.trim(), address: address.text.trim());
    await s.reloadBusinesses();
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

class BusinessesScreen extends StatelessWidget {
  const BusinessesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text(t('Businesses'))),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: ZColors.orange,
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text(t('Add business'), style: const TextStyle(color: Colors.white)),
        onPressed: () async {
          final n = await askText(context, t('Add business'));
          if (n == null) return;
          final id = await s.repo.createBusiness(n);
          await s.reloadBusinesses();
          await s.switchBusiness(id);
        },
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Text(
            'Each business keeps its own ingredients, recipes, packaging, prices, reports and settings.',
            style: TextStyle(color: context.dim),
          ),
          const SizedBox(height: 10),
          for (final b in s.businesses) ...[
            Card(
              child: ListTile(
                leading: Icon(Icons.storefront, color: b.id == s.business?.id ? ZColors.orange : null),
                title: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(b.id == s.business?.id ? 'Active' : 'Tap to switch'),
                onTap: () => s.switchBusiness(b.id),
                trailing: s.businesses.length > 1
                    ? IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          final first = await confirm(
                            context,
                            'Delete ${b.name}?',
                            'This deletes ALL data of ${b.name}: ingredients, recipes, history and reports. It cannot be undone. Make a backup first.',
                            yes: 'Continue',
                            danger: true,
                          );
                          if (!first || !context.mounted) return;
                          final typed = await askText(context, 'Type the business name to confirm', label: 'Name');
                          if (typed?.trim() != b.name.trim()) {
                            if (context.mounted) toast(context, 'Name did not match. Nothing deleted.');
                            return;
                          }
                          await s.repo.deleteBusiness(b.id);
                          await s.reloadBusinesses();
                        },
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});
  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  String type = 'ingredient';
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Categories'))),
      floatingActionButton: FloatingActionButton(
        backgroundColor: ZColors.orange,
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () async {
          final n = await askText(context, 'New category');
          if (n == null || !context.mounted) return;
          final s = context.read<AppState>();
          await s.repo.addCategory(s.bid, type, n);
          s.changed();
        },
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'ingredient', label: Text('Ingredients')),
                ButtonSegment(value: 'recipe', label: Text('Recipes')),
                ButtonSegment(value: 'packaging', label: Text('Packaging')),
              ],
              selected: {type},
              onSelectionChanged: (v) => setState(() => type = v.first),
            ),
          ),
          Expanded(
            child: Loader<List<Category>>(
              key: ValueKey(type),
              load: (s) => s.repo.categories(s.bid, type),
              builder: (context, cats) => ListView(
                children: [
                  for (final c in cats)
                    ListTile(
                      title: Text(c.name),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () async {
                              final n = await askText(context, 'Rename', initial: c.name);
                              if (n == null || !context.mounted) return;
                              final s = context.read<AppState>();
                              await s.repo.renameCategory(c.id, n);
                              s.changed();
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18),
                            onPressed: () async {
                              if (!await confirm(
                                context,
                                t('Are you sure?'),
                                'Delete category ${c.name}? Items in it stay, without a category.',
                                danger: true,
                              )) {
                                return;
                              }
                              if (!context.mounted) return;
                              final s = context.read<AppState>();
                              await s.repo.deleteCategory(c.id);
                              s.changed();
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
