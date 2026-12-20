import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/costing.dart';
import '../../core/money.dart';
import '../../core/units.dart';
import '../../l10n/strings.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/loader.dart';
import 'recipe_editor_screen.dart';

/// Scale any recipe (e.g. 2 kg Pizza Sauce → 5 kg) and see new quantities and costs.
class BatchScreen extends StatefulWidget {
  const BatchScreen({super.key});
  @override
  State<BatchScreen> createState() => _BatchScreenState();
}

class _BatchScreenState extends State<BatchScreen> {
  int? rid;
  final want = TextEditingController();
  String? unit;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Batch Calculator'))),
      body: Loader<CostEngine>(
        load: (s) => s.repo.engine(s.bid),
        builder: (context, e) {
          final recipes = e.recipes.values.toList()
            ..sort((a, b) {
              if (a.isSubRecipe != b.isSubRecipe) return a.isSubRecipe ? -1 : 1;
              return a.name.toLowerCase().compareTo(b.name.toLowerCase());
            });
          final r = rid == null ? null : e.recipes[rid];
          final orig = r == null ? null : e.recipeCost(r.id!);
          Recipe? scaled;
          String? err;
          final w = M.tryParse(want.text);
          if (r != null && w != null) {
            if (w <= Decimal.zero) {
              err = 'Desired quantity must be more than zero';
            } else {
              try {
                scaled = CostEngine.scale(r, w, newOutputUnit: unit ?? r.outputUnit);
              } catch (_) {
                err = 'Use a unit of the same kind as the original batch';
              }
            }
          }
          final sc = scaled == null ? null : e.costOf(scaled);
          final unitChoices = r == null
              ? <String>[]
              : [
                  for (final u in Units.allCodes)
                    if (Units.dimOf(u) != null && Units.dimOf(u) == (Units.dimOf(r.outputUnit) ?? Dim.count)) u,
                ];
          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 30),
            children: [
              const PageHeader(icon: Icons.blender_outlined, title: 'Batch Calculator', subtitle: 'Scale a recipe for bulk production'),
              const SizedBox(height: 12),
              if (recipes.isEmpty)
                const EmptyState(icon: Icons.blender_outlined, text: 'Create a recipe first, e.g. 2 kg Pizza Sauce.')
              else ...[
                DropdownButtonFormField<int>(
                  initialValue: rid,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: t('Select recipe')),
                  items: [
                    for (final x in recipes)
                      DropdownMenuItem(value: x.id, child: Text('${x.name}  (${M.num(x.outputQty)} ${Units.short(x.outputUnit)})')),
                  ],
                  onChanged: (v) => setState(() {
                    rid = v;
                    unit = e.recipes[v]!.outputUnit;
                    want.clear();
                  }),
                ),
                if (r != null) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          KV(t('Original batch'), '${M.num(r.outputQty)} ${Units.short(r.outputUnit)}', bold: true),
                          KV('Original batch cost', M.rs(orig!.foodCost)),
                          KV('Cost per ${Units.short(orig.outputBaseUnit)}', M.unitRs(orig.foodCostPerBase)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: want,
                          onChanged: (_) => setState(() {}),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(labelText: t('Desired batch quantity')),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 110,
                        child: DropdownButtonFormField<String>(
                          initialValue: unitChoices.contains(unit) ? unit : null,
                          items: [for (final u in unitChoices) DropdownMenuItem(value: u, child: Text(Units.label(u)))],
                          onChanged: (v) => setState(() => unit = v),
                        ),
                      ),
                    ],
                  ),
                  if (err != null) Padding(padding: const EdgeInsets.only(top: 8), child: WarningBox([err])),
                ],
                if (scaled != null && sc != null) ...[
                  SectionTitle('${t('New batch')}: ${M.num(scaled.outputQty)} ${Units.short(scaled.outputUnit)}'),
                  Card(
                    child: Column(
                      children: [
                        for (var k = 0; k < sc.lines.length; k++)
                          ListTile(
                            dense: true,
                            title: Text(sc.lines[k].name, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text('was ${M.num(r!.items[k].qty)} ${Units.short(r.items[k].unit)}'),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${M.num(sc.lines[k].qty)} ${Units.short(sc.lines[k].unit)}',
                                  style: const TextStyle(fontWeight: FontWeight.w800, color: ZColors.orange),
                                ),
                                Text(M.rs(sc.lines[k].cost), style: TextStyle(fontSize: 11.5, color: context.dim)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (!sc.complete) ...[WarningBox(sc.warnings), const SizedBox(height: 10)],
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          KV('New batch cost', M.rs(sc.foodCost), bold: true, color: ZColors.orange),
                          if (sc.outputBaseUnit != 'pc') ...[
                            KV(
                              'Cost per ${sc.outputBaseUnit == 'g' ? 'KG' : 'Litre'}',
                              M.rs(sc.foodCostPerBase == null ? null : sc.foodCostPerBase! * Decimal.fromInt(1000)),
                            ),
                            KV(
                              'Cost per 100 ${Units.short(sc.outputBaseUnit)}',
                              M.rs(sc.foodCostPerBase == null ? null : sc.foodCostPerBase! * Decimal.fromInt(100)),
                            ),
                          ],
                          KV('Cost per ${Units.short(sc.outputBaseUnit)}', M.unitRs(sc.foodCostPerBase)),
                          if (sc.packagingCost > Decimal.zero) KV(t('Packaging Cost'), M.rs(sc.packagingCost)),
                          if (sc.otherCost > Decimal.zero) KV(t('Other Direct Costs'), M.rs(sc.otherCost)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    icon: const Icon(Icons.save_outlined),
                    label: Text(t('Save as new recipe')),
                    onPressed: () {
                      final d = scaled!.copy(keepId: false)
                        ..name = '${r!.name} ${M.num(scaled.outputQty)}${Units.short(scaled.outputUnit)}'
                        ..parentId = r.id;
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecipeEditorScreen(draft: d)));
                    },
                  ),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}
