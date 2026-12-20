import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/money.dart';
import '../../l10n/strings.dart';
import '../theme.dart';

/// "Zahi Food Coster" word mark with chef hat.
class BrandTitle extends StatelessWidget {
  final bool showTagline;
  const BrandTitle({super.key, this.showTagline = true});
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.restaurant_menu_rounded, color: ZColors.orange, size: 24),
                const SizedBox(width: 6),
                Text(
                  'Zahi ',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: context.fg),
                ),
                const Text(
                  'Food Coster',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: ZColors.orange),
                ),
              ],
            ),
            if (showTagline) Text('by Zahi Tech', style: TextStyle(fontSize: 11, color: context.dim, letterSpacing: 0.4)),
          ],
        ),
      ),
    );
  }
}

/// Screen header card: icon, title, subtitle, optional action.
class PageHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;
  const PageHeader({super.key, required this.icon, required this.title, this.subtitle, this.action});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(colors: context.isDark ? [ZColors.navyCard, ZColors.navy2] : [Colors.white, const Color(0xFFFFF3E8)]),
        border: Border.all(color: context.line),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: ZColors.orange.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: ZColors.orange, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 12.5, color: context.dim)),
              ],
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(color: ZColors.orange, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ),
        if (trailing != null) trailing!,
      ],
    ),
  );
}

/// Colourful statistic tile.
class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final String? hint;
  const StatCard({super.key, required this.label, required this.value, required this.icon, required this.color, this.onTap, this.hint});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                color.withValues(alpha: context.isDark ? 0.38 : 0.16),
                color.withValues(alpha: context.isDark ? 0.12 : 0.05),
              ],
            ),
            border: Border.all(color: color.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Icon(icon, color: context.isDark ? Colors.white : color, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.dim),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    ),
                    if (hint != null)
                      Text(
                        hint!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10.5, color: context.dim),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Quick menu tile with orange icon block.
class MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const MenuTile({super.key, required this.icon, required this.title, required this.subtitle, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  gradient: const LinearGradient(colors: [ZColors.orange, ZColors.orangeDeep]),
                ),
                child: Icon(icon, color: Colors.white, size: 25),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: context.dim),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.dim, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.text, this.action});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 56, color: context.dim.withValues(alpha: 0.6)),
        const SizedBox(height: 12),
        Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.dim),
        ),
        if (action != null) ...[const SizedBox(height: 16), action!],
      ],
    ),
  );
}

class WarningBox extends StatelessWidget {
  final List<String> warnings;
  final String? title;
  const WarningBox(this.warnings, {super.key, this.title});
  @override
  Widget build(BuildContext context) {
    if (warnings.isEmpty) return const SizedBox.shrink();
    final shown = warnings.toSet().take(6).toList();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ZColors.amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ZColors.amber.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: ZColors.amber, size: 20),
              const SizedBox(width: 6),
              Expanded(
                child: Text(title ?? t('Missing information'), style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final w in shown) Text('• $w', style: const TextStyle(fontSize: 12.5)),
          if (warnings.toSet().length > shown.length)
            Text('+ ${warnings.toSet().length - shown.length} more', style: TextStyle(fontSize: 12, color: context.dim)),
        ],
      ),
    );
  }
}

/// Decimal number input. Accepts digits and one dot; never negative unless allowed.
class NumField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? suffix;
  final bool required;
  final bool allowZero;
  final ValueChanged<String>? onChanged;
  const NumField({
    super.key,
    required this.controller,
    required this.label,
    this.suffix,
    this.required = false,
    this.allowZero = true,
    this.onChanged,
  });
  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
    decoration: InputDecoration(labelText: label, suffixText: suffix),
    onChanged: onChanged,
    validator: (v) {
      final s = (v ?? '').trim();
      if (s.isEmpty) return required ? 'Required' : null;
      final d = M.tryParse(s);
      if (d == null) return 'Enter a valid number';
      if (d < Decimal.zero) return 'Cannot be negative';
      if (!allowZero && d == Decimal.zero) return 'Must be more than zero';
      return null;
    },
  );
}

Future<bool> confirm(BuildContext context, String title, String message, {String? yes, bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('Cancel'))),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: ZColors.red) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(yes ?? t('Yes')),
        ),
      ],
    ),
  );
  return r ?? false;
}

Future<String?> askText(BuildContext context, String title, {String initial = '', String label = 'Name'}) async {
  final c = TextEditingController(text: initial);
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: InputDecoration(labelText: t(label)),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(t('Save'))),
      ],
    ),
  );
  return (r == null || r.isEmpty) ? null : r;
}

void toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: error ? ZColors.red : null));
}

/// Picks a photo, shrinks it and keeps a private copy in the app folder.
Future<String?> pickImage(BuildContext context) async {
  final src = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (c) => SafeArea(
      child: Wrap(
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Camera'),
            onTap: () => Navigator.pop(c, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Gallery'),
            onTap: () => Navigator.pop(c, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (src == null) return null;
  final x = await ImagePicker().pickImage(source: src, maxWidth: 900, imageQuality: 78);
  if (x == null) return null;
  final dir = await getApplicationDocumentsDirectory();
  final folder = Directory(p.join(dir.path, 'images'));
  await folder.create(recursive: true);
  final dest = p.join(folder.path, 'img_${DateTime.now().millisecondsSinceEpoch}${p.extension(x.path)}');
  await File(x.path).copy(dest);
  return dest;
}

class ItemThumb extends StatelessWidget {
  final String? path;
  final IconData fallback;
  final double size;
  const ItemThumb(this.path, {super.key, this.fallback = Icons.inventory_2_outlined, this.size = 58});
  @override
  Widget build(BuildContext context) {
    final f = path == null ? null : File(path!);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: size,
        height: size,
        color: ZColors.orange.withValues(alpha: 0.12),
        child: f != null && f.existsSync() ? Image.file(f, fit: BoxFit.cover) : Icon(fallback, color: ZColors.orange, size: size * 0.48),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  const Pill(this.text, {super.key, this.color = ZColors.orange});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.6)),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.isDark ? Colors.white : color),
    ),
  );
}

/// Label: value row used in summaries.
class KV extends StatelessWidget {
  final String k;
  final String v;
  final bool bold;
  final Color? color;
  const KV(this.k, this.v, {super.key, this.bold = false, this.color});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(k, style: TextStyle(color: context.dim, fontSize: 13.5)),
        ),
        Text(
          v,
          style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: bold ? 15.5 : 13.5, color: color),
        ),
      ],
    ),
  );
}

Color pctColor(Decimal? pct, Decimal? target) {
  if (pct == null) return ZColors.textDim;
  if (target != null && pct > target) return ZColors.red;
  return ZColors.green;
}

String fmtDate(DateTime d) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day.toString().padLeft(2, '0')} ${m[d.month - 1]} ${d.year}';
}

String fmtDateTime(DateTime d) => '${fmtDate(d)}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
