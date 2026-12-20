import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'db.dart';

class BackupInfo {
  final int schemaVersion;
  final DateTime? exportedAt;
  final int businesses;
  final int ingredients;
  final int recipes;
  BackupInfo(this.schemaVersion, this.exportedAt, this.businesses, this.ingredients, this.recipes);
}

class BackupException implements Exception {
  final String message;
  BackupException(this.message);
  @override
  String toString() => message;
}

/// Full backup of every business: all tables plus recipe / ingredient
/// pictures, in one JSON file (.zfc).
class BackupService {
  static const String appTag = 'zahi_food_coster';
  static const String extension = 'zfc';

  final Database db;

  /// Folder where pictures are restored to.
  final String? imagesDir;
  BackupService(this.db, {this.imagesDir});

  Future<List<int>> export() async {
    final tables = <String, Object?>{};
    final images = <String, String>{};
    final existing = {for (final r in await db.rawQuery("SELECT name FROM sqlite_master WHERE type='table'")) r['name'] as String};
    for (final t in AppDb.tables) {
      if (!existing.contains(t)) continue;
      final rows = await db.query(t);
      tables[t] = rows;
      if (t == 'ingredients' || t == 'recipes') {
        for (final r in rows) {
          final path = r['image_path'] as String?;
          if (path != null && path.isNotEmpty && !images.containsKey(path)) {
            final f = File(path);
            if (await f.exists()) images[path] = base64Encode(await f.readAsBytes());
          }
        }
      }
    }
    final data = {
      'app': appTag,
      'schema_version': AppDb.schemaVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'tables': tables,
      'images': images,
    };
    return utf8.encode(jsonEncode(data));
  }

  /// Checks a backup file before anything is changed.
  static BackupInfo validate(List<int> bytes) {
    Map<String, dynamic> data;
    try {
      data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    } catch (_) {
      throw BackupException('This file is not a Zahi Food Coster backup.');
    }
    if (data['app'] != appTag) throw BackupException('This file is not a Zahi Food Coster backup.');
    final v = data['schema_version'];
    if (v is! int) throw BackupException('Backup version is missing.');
    if (v > AppDb.schemaVersion) {
      throw BackupException('This backup was made by a newer version of the app. Please update the app first.');
    }
    final tables = data['tables'];
    if (tables is! Map) throw BackupException('Backup is damaged (no tables).');
    for (final t in ['businesses', 'ingredients', 'recipes']) {
      if (tables[t] is! List) throw BackupException('Backup is damaged ($t missing).');
    }
    return BackupInfo(
      v,
      DateTime.tryParse('${data['exported_at']}'),
      (tables['businesses'] as List).length,
      (tables['ingredients'] as List).length,
      (tables['recipes'] as List).length,
    );
  }

  /// Replaces ALL data with the backup. Call only after the user confirmed.
  /// Runs in one transaction: if anything fails, the old data stays.
  Future<void> restore(List<int> bytes) async {
    validate(bytes);
    final data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    final tables = data['tables'] as Map<String, dynamic>;
    final images = (data['images'] as Map?)?.cast<String, String>() ?? {};
    final pathMap = <String, String>{};
    if (imagesDir != null && images.isNotEmpty) {
      await Directory(imagesDir!).create(recursive: true);
      var n = 0;
      for (final e in images.entries) {
        final name = 'restored_${DateTime.now().millisecondsSinceEpoch}_${n++}${p.extension(e.key)}';
        final f = File(p.join(imagesDir!, name));
        await f.writeAsBytes(base64Decode(e.value));
        pathMap[e.key] = f.path;
      }
    }
    // Columns that exist now, so an older backup still restores.
    final cols = <String, Set<String>>{};
    for (final t in AppDb.tables) {
      final info = await db.rawQuery('PRAGMA table_info($t)');
      cols[t] = info.map((r) => r['name'] as String).toSet();
    }
    await db.transaction((txn) async {
      await txn.execute('PRAGMA defer_foreign_keys = ON');
      for (final t in AppDb.tables.reversed) {
        await txn.delete(t);
      }
      for (final t in AppDb.tables) {
        final rows = tables[t];
        if (rows is! List) continue;
        for (final r in rows) {
          final row = Map<String, Object?>.from(r as Map)..removeWhere((k, _) => !cols[t]!.contains(k));
          final img = row['image_path'];
          if (img is String && img.isNotEmpty) row['image_path'] = pathMap[img] ?? img;
          await txn.insert(t, row);
        }
      }
    });
  }

  static String fileName() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'ZahiFoodCoster_${n.year}${two(n.month)}${two(n.day)}_${two(n.hour)}${two(n.minute)}.$extension';
  }
}
