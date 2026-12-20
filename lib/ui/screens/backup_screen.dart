import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/backup.dart';
import '../../data/drive_backup.dart';
import '../../data/export.dart';
import '../../l10n/strings.dart';
import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  final driveSvc = DriveBackup();
  bool busy = false;
  String? status;
  List<DriveFileInfo>? driveFiles;

  Future<BackupService> _svc() async {
    final s = context.read<AppState>();
    final dir = await getApplicationDocumentsDirectory();
    return BackupService(s.repo.db, imagesDir: p.join(dir.path, 'images'));
  }

  Future<void> _run(String label, Future<void> Function() job) async {
    setState(() {
      busy = true;
      status = label;
    });
    try {
      await job();
    } catch (e) {
      if (mounted) toast(context, _friendly(e), error: true);
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          status = null;
        });
      }
    }
  }

  String _friendly(Object e) {
    final s = e.toString();
    if (e is BackupException) return e.message;
    if (s.contains('canceled') || s.contains('cancelled')) return 'Cancelled';
    if (s.contains('SocketException') || s.contains('Failed host lookup')) return 'No internet connection';
    if (s.contains('clientConfigurationError') || s.contains('DEVELOPER_ERROR') || s.contains('10:')) {
      return 'Google Drive is not set up for this app yet. See the Google Drive setup guide.';
    }
    return 'Failed: $s';
  }

  // ------------------------------------------------------------ local
  Future<void> _exportLocal() => _run('Preparing backup…', () async {
    final bytes = Uint8List.fromList(await (await _svc()).export());
    final uri = await FilePicker.saveFile(fileName: BackupService.fileName(), bytes: bytes, mimeType: 'application/octet-stream');
    if (mounted && uri != null) toast(context, 'Backup saved on phone');
  });

  Future<void> _shareLocal() => _run('Preparing backup…', () async {
    final bytes = await (await _svc()).export();
    final f = await Exporter.tempFile(BackupService.fileName(), bytes);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: 'Zahi Food Coster backup'));
  });

  Future<void> _importLocal() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty || !mounted) return;
    final f = files.first;
    final bytes = await f.xFile.readAsBytes();
    await _restore(bytes);
  }

  Future<void> _restore(List<int> bytes) async {
    BackupInfo info;
    try {
      info = BackupService.validate(bytes);
    } on BackupException catch (e) {
      if (mounted) toast(context, e.message, error: true);
      return;
    }
    if (!mounted) return;
    final ok = await confirm(
      context,
      'Restore this backup?',
      'Backup date: ${info.exportedAt == null ? '-' : fmtDateTime(info.exportedAt!)}\n'
          'Businesses: ${info.businesses}, ingredients: ${info.ingredients}, recipes: ${info.recipes}\n\n'
          'ALL data now in the app will be replaced by this backup. Make a backup of the current data first if you need it.',
      yes: 'Replace & restore',
      danger: true,
    );
    if (!ok) return;
    await _run('Restoring…', () async {
      await (await _svc()).restore(bytes);
      if (!mounted) return;
      await context.read<AppState>().reloadBusinesses();
      if (mounted) toast(context, 'Restore complete');
    });
  }

  // ------------------------------------------------------------ drive
  Future<void> _driveBackup() => _run('Uploading to Google Drive…', () async {
    final s = context.read<AppState>();
    final bytes = await (await _svc()).export();
    final f = await driveSvc.upload(bytes, BackupService.fileName());
    driveFiles = null;
    await s.prefs.setString('last_drive_backup', DateTime.now().toIso8601String());
    if (mounted) toast(context, 'Saved to Google Drive: ${f.name}');
  });

  Future<void> _driveList() => _run('Loading Google Drive backups…', () async {
    driveFiles = await driveSvc.list();
  });

  Future<void> _driveRestore(DriveFileInfo f) async {
    List<int>? bytes;
    await _run('Downloading…', () async {
      bytes = await driveSvc.download(f.id);
    });
    if (bytes != null) await _restore(bytes!);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final last = DateTime.tryParse(s.prefs.getString('last_drive_backup') ?? '');
    return Scaffold(
      appBar: AppBar(title: Text(t('Backup & Restore'))),
      body: AbsorbPointer(
        absorbing: busy,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 30),
          children: [
            const PageHeader(
              icon: Icons.cloud_sync_outlined,
              title: 'Backup & Restore',
              subtitle: 'All businesses, recipes, prices and history',
            ),
            if (busy) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(color: ZColors.orange),
              Padding(padding: const EdgeInsets.only(top: 6), child: Text(status ?? '')),
            ],
            SectionTitle('Phone backup (no internet needed)'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.save_alt, color: ZColors.orange),
                    title: const Text('Save backup file to phone'),
                    subtitle: const Text('Choose a folder, e.g. Downloads'),
                    onTap: _exportLocal,
                  ),
                  ListTile(
                    leading: const Icon(Icons.share, color: ZColors.orange),
                    title: const Text('Share backup file'),
                    subtitle: const Text('Send to WhatsApp, Gmail or another phone'),
                    onTap: _shareLocal,
                  ),
                  ListTile(
                    leading: const Icon(Icons.restore, color: ZColors.red),
                    title: const Text('Restore from backup file'),
                    subtitle: const Text('Pick a .zfc file. You will be asked to confirm.'),
                    onTap: _importLocal,
                  ),
                ],
              ),
            ),
            SectionTitle(t('Google Drive')),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.cloud_upload_outlined, color: ZColors.orange),
                    title: const Text('Backup to Google Drive'),
                    subtitle: Text(last == null ? 'Never backed up to Drive' : 'Last: ${fmtDateTime(last)}'),
                    onTap: _driveBackup,
                  ),
                  ListTile(
                    leading: const Icon(Icons.cloud_download_outlined, color: ZColors.blue),
                    title: const Text('Restore from Google Drive'),
                    subtitle: const Text('Shows backups this app saved in your Drive'),
                    onTap: _driveList,
                  ),
                  if (driveFiles != null)
                    if (driveFiles!.isEmpty)
                      const Padding(padding: EdgeInsets.all(12), child: Text('No backups found in Google Drive'))
                    else
                      for (final f in driveFiles!)
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.description_outlined),
                          title: Text(f.name),
                          subtitle: Text(
                            '${f.modified == null ? '' : fmtDateTime(f.modified!.toLocal())}'
                            '${f.size == null ? '' : ' • ${(f.size! / 1024).toStringAsFixed(1)} KB'}',
                          ),
                          trailing: TextButton(onPressed: () => _driveRestore(f), child: Text(t('Restore'))),
                        ),
                  ListTile(
                    leading: const Icon(Icons.link_off),
                    title: const Text('Disconnect Google account'),
                    onTap: () async {
                      await driveSvc.disconnect();
                      if (context.mounted) toast(context, 'Disconnected');
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Backups include every business, ingredient, recipe, packaging, price history, snapshots, wastage records, settings and pictures. '
              'Restore never runs without your confirmation.',
              style: TextStyle(color: context.dim, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
