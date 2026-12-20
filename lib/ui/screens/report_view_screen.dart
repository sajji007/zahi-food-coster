import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/export.dart';
import '../../data/reports.dart';
import '../../data/repo.dart';
import '../../l10n/strings.dart';
import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ReportViewScreen extends StatefulWidget {
  final ReportKind kind;
  const ReportViewScreen({super.key, required this.kind});
  @override
  State<ReportViewScreen> createState() => _ReportViewScreenState();
}

class _ReportViewScreenState extends State<ReportViewScreen> {
  String period = 'month';
  DateTimeRange? custom;
  int? cat;
  int? recipe;
  List<Category> cats = [];
  Map<int, String> recipes = {};
  ReportTable? table;
  bool busy = false;

  ReportKind get k => widget.kind;

  @override
  void initState() {
    super.initState();
    if (!k.usesDates) period = 'all';
    _init();
  }

  Future<void> _init() async {
    final s = context.read<AppState>();
    final type = k == ReportKind.ingredientList ? 'ingredient' : (k == ReportKind.packagingCost ? 'packaging' : 'recipe');
    cats = await s.repo.categories(s.bid, type);
    if (k.usesRecipe) recipes = {for (final r in await s.repo.recipes(s.bid)) r.id!: r.name};
    await _run();
  }

  ReportFilter _filter() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime? from, to;
    String label = 'All time';
    switch (period) {
      case 'today':
        from = today;
        to = today.add(const Duration(days: 1));
        label = 'Today';
      case 'week':
        from = today.subtract(Duration(days: today.weekday - 1));
        to = today.add(const Duration(days: 1));
        label = 'This week';
      case 'month':
        from = DateTime(now.year, now.month, 1);
        to = today.add(const Duration(days: 1));
        label = 'This month';
      case 'custom':
        if (custom != null) {
          from = custom!.start;
          to = custom!.end.add(const Duration(days: 1));
          label = '${fmtDate(custom!.start)} – ${fmtDate(custom!.end)}';
        }
    }
    return ReportFilter(from: from, to: to, categoryId: cat, recipeId: recipe, label: label);
  }

  Future<void> _run() async {
    setState(() => busy = true);
    final s = context.read<AppState>();
    try {
      table = await Reports.build(s.repo, s.bid, k, _filter());
    } catch (e) {
      if (mounted) toast(context, 'Report error: $e', error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<Uint8List> _pdf() async {
    final s = context.read<AppState>();
    final brand = (await s.repo.setting(s.bid, 'branding')) != '0';
    return Exporter.pdf(table!, business: s.business!.name, branding: brand);
  }

  Future<void> _export(String how) async {
    if (table == null) return;
    final s = context.read<AppState>();
    final base = '${Exporter.safeName(k.title)}_${DateTime.now().millisecondsSinceEpoch}';
    try {
      switch (how) {
        case 'pdf':
          final bytes = await _pdf();
          final uri = await FilePicker.saveFile(fileName: '$base.pdf', bytes: bytes, mimeType: 'application/pdf');
          if (mounted && uri != null) toast(context, 'PDF saved');
        case 'excel':
          final bytes = Uint8List.fromList(Exporter.excel(table!, business: s.business!.name));
          final uri = await FilePicker.saveFile(
            fileName: '$base.xlsx',
            bytes: bytes,
            mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          );
          if (mounted && uri != null) toast(context, 'Excel saved');
        case 'print':
          final bytes = await _pdf();
          await Printing.layoutPdf(onLayout: (_) async => bytes, name: k.title);
        case 'share':
          final f = await Exporter.tempFile('$base.pdf', await _pdf());
          await SharePlus.instance.share(
            ShareParams(
              files: [XFile(f.path, mimeType: 'application/pdf')],
              text: '${k.title} - ${s.business!.name}',
            ),
          );
        case 'share_xlsx':
          final f = await Exporter.tempFile('$base.xlsx', Exporter.excel(table!, business: s.business!.name));
          await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: k.title));
      }
    } catch (e) {
      if (mounted) toast(context, 'Export failed: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = table;
    return Scaffold(
      appBar: AppBar(title: Text(k.title, style: const TextStyle(fontSize: 16))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (k.usesDates)
                  for (final p in [
                    ('today', t('Today')),
                    ('week', t('This Week')),
                    ('month', t('This Month')),
                    ('custom', t('Custom')),
                    ('all', 'All'),
                  ])
                    ChoiceChip(
                      label: Text(p.$2),
                      selected: period == p.$1,
                      onSelected: (_) async {
                        if (p.$1 == 'custom') {
                          final dr = await showDateRangePicker(
                            context: context,
                            firstDate: DateTime(2015),
                            lastDate: DateTime(2100),
                            initialDateRange: custom,
                          );
                          if (dr == null) return;
                          custom = dr;
                        }
                        period = p.$1;
                        _run();
                      },
                    ),
              ],
            ),
          ),
          if (k.usesCategory || k.usesRecipe)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
              child: Row(
                children: [
                  if (k.usesCategory)
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        initialValue: cat,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: t('Category')),
                        items: [
                          DropdownMenuItem(value: null, child: Text(t('All'))),
                          for (final c in cats) DropdownMenuItem(value: c.id, child: Text(c.name)),
                        ],
                        onChanged: (v) {
                          cat = v;
                          _run();
                        },
                      ),
                    ),
                  if (k.usesCategory && k.usesRecipe) const SizedBox(width: 8),
                  if (k.usesRecipe)
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        initialValue: recipe,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: t('Recipe')),
                        items: [
                          DropdownMenuItem(value: null, child: Text(t('All'))),
                          for (final e in recipes.entries)
                            DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value, overflow: TextOverflow.ellipsis),
                            ),
                        ],
                        onChanged: (v) {
                          recipe = v;
                          _run();
                        },
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: busy || r == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    children: [
                      Text(r.subtitle, style: TextStyle(color: context.dim, fontSize: 12)),
                      const SizedBox(height: 6),
                      if (r.rows.isEmpty)
                        const EmptyState(icon: Icons.inbox_outlined, text: 'No data for the selected filters.')
                      else
                        Card(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              columnSpacing: 14,
                              headingRowHeight: 38,
                              dataRowMinHeight: 34,
                              dataRowMaxHeight: 46,
                              headingTextStyle: const TextStyle(fontWeight: FontWeight.w800, color: ZColors.orange),
                              columns: [
                                for (var i = 0; i < r.columns.length; i++)
                                  DataColumn(label: Text(r.columns[i]), numeric: r.numeric.contains(i)),
                              ],
                              rows: [
                                for (final row in r.rows)
                                  DataRow(
                                    cells: [
                                      for (final c in row)
                                        DataCell(
                                          Text(c, style: TextStyle(color: c.contains('OVER') || c == 'MISSING' ? ZColors.red : null)),
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      for (final s in r.summary) Text(s, style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (r.note != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(r.note!, style: TextStyle(fontSize: 12, color: context.dim)),
                        ),
                    ],
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: Row(
                children: [
                  Expanded(child: _btn(Icons.picture_as_pdf, 'PDF', ZColors.red, () => _export('pdf'))),
                  const SizedBox(width: 6),
                  Expanded(child: _btn(Icons.grid_on, 'Excel', ZColors.green, () => _export('excel'))),
                  const SizedBox(width: 6),
                  Expanded(child: _btn(Icons.print_outlined, t('Print'), ZColors.blue, () => _export('print'))),
                  const SizedBox(width: 6),
                  Expanded(
                    child: PopupMenuButton<String>(
                      onSelected: _export,
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'share', child: Text('Share PDF (WhatsApp)')),
                        PopupMenuItem(value: 'share_xlsx', child: Text('Share Excel')),
                      ],
                      child: _btn(Icons.share, 'Share', const Color(0xFF25D366), null),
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

  Widget _btn(IconData i, String label, Color c, VoidCallback? onTap) => Material(
    color: c,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: SizedBox(
        height: 46,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(i, color: Colors.white, size: 18),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ),
  );
}
