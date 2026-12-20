import 'dart:convert';
import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zahi_food_coster/core/money.dart';
import 'package:zahi_food_coster/core/quick_cost.dart';
import 'package:zahi_food_coster/data/backup.dart';
import 'package:zahi_food_coster/data/db.dart';
import 'package:zahi_food_coster/data/repo.dart';

Decimal d(String s) => Decimal.parse(s);

void main() {
  sqfliteFfiInit();

  group('Quick cost calculation', () {
    test('total, food cost %, gross and missing prices', () {
      final q = QuickCost(
        businessId: 1,
        name: 'Zinger Burger',
        sellingPrice: d('450'),
        lines: [
          QuickLine(name: 'Chicken', amount: d('95.5')),
          QuickLine(name: 'Bun', amount: d('25')),
          QuickLine(name: 'Sauce', amount: d('12.25')),
          QuickLine(name: 'Cheese slice'), // no price yet
          QuickLine(), // empty row
        ],
      );
      expect(q.total, d('132.75'));
      expect(q.missing.map((l) => l.name), ['Cheese slice']);
      final a = q.analysis(d('35'));
      expect(M.round(a.foodCostPct!), d('29.5'));
      expect(a.grossContribution, d('317.25'));
      expect(M.round(a.suggestedPrice!), d('379.29'));
      expect(a.overTarget, isFalse);
    });
    test('any number of rows, negative flagged', () {
      final q = QuickCost(
        businessId: 1,
        lines: [for (var i = 1; i <= 10; i++) QuickLine(name: 'x$i', amount: d('1.1'))],
      );
      expect(q.total, d('11'));
      q.lines.add(QuickLine(name: 'bad', amount: d('-5')));
      expect(q.hasNegative, isTrue);
      expect(QuickCost(businessId: 1).total, Decimal.zero);
    });
  });

  group('Quick cost database', () {
    late Directory tmp;
    late Database db;
    late Repo repo;
    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('zfcq');
      db = await AppDb.open(path: '${tmp.path}/q.db', factory: databaseFactoryFfi);
      repo = Repo(db);
    });
    tearDown(() async {
      await db.close();
      await tmp.delete(recursive: true);
    });

    test('save, edit, delete, kept per business', () async {
      final a = await repo.createBusiness('Lounge');
      final b = await repo.createBusiness('Other');
      final q = QuickCost(
        businessId: a,
        name: 'Loaded Fries',
        sellingPrice: d('320'),
        lines: [
          QuickLine(name: 'Fries', amount: d('60')),
          QuickLine(name: 'Sauce', amount: d('25')),
          QuickLine(),
        ],
      );
      final id = await repo.saveQuickCost(q);
      var list = await repo.quickCosts(a);
      expect(list.single.total, d('85'));
      expect(list.single.lines.length, 2); // empty row not saved
      expect(await repo.quickCosts(b), isEmpty);

      list.single.lines.add(QuickLine(name: 'Cheese', amount: d('40')));
      await repo.saveQuickCost(list.single);
      list = await repo.quickCosts(a);
      expect(list.single.id, id);
      expect(list.single.total, d('125'));

      await repo.deleteQuickCost(a, id);
      expect(await repo.quickCosts(a), isEmpty);
    });

    test('saved costs survive restart and are in backups', () async {
      final a = await repo.createBusiness('Lounge');
      await repo.saveQuickCost(
        QuickCost(
          businessId: a,
          name: 'Shawarma',
          lines: [QuickLine(name: 'Chicken', amount: d('70'))],
        ),
      );
      final bytes = await BackupService(db).export();
      await db.close();
      db = await AppDb.open(path: '${tmp.path}/q.db', factory: databaseFactoryFfi);
      repo = Repo(db);
      expect((await repo.quickCosts(a)).single.name, 'Shawarma');
      await repo.deleteQuickCost(a, (await repo.quickCosts(a)).single.id!);
      await BackupService(db).restore(bytes);
      expect((await repo.quickCosts(a)).single.total, d('70'));
    });
  });

  test('database from version 1 upgrades to version 2 without losing data', () async {
    final tmp = await Directory.systemTemp.createTemp('zfcm');
    final path = '${tmp.path}/m.db';
    var db = await AppDb.open(path: path, factory: databaseFactoryFfi, version: 1);
    final bid = await Repo(db).createBusiness('Lounge');
    // v1 backup (no quick cost tables) taken before upgrade
    final v1Backup = jsonDecode(utf8.decode(await BackupService(db).export())) as Map<String, dynamic>;
    await db.close();

    db = await AppDb.open(path: path, factory: databaseFactoryFfi);
    final repo = Repo(db);
    expect((await repo.businesses()).single.id, bid);
    await repo.saveQuickCost(
      QuickCost(
        businessId: bid,
        name: 'Tea',
        lines: [QuickLine(name: 'Milk', amount: d('30'))],
      ),
    );
    expect((await repo.quickCosts(bid)).single.total, d('30'));

    // an old backup still restores in the new version
    v1Backup['schema_version'] = 1;
    (v1Backup['tables'] as Map).remove('quick_costs');
    (v1Backup['tables'] as Map).remove('quick_cost_items');
    await BackupService(db).restore(utf8.encode(jsonEncode(v1Backup)));
    expect((await repo.businesses()).single.name, 'Lounge');
    expect(await repo.quickCosts(bid), isEmpty);
    await db.close();
    await tmp.delete(recursive: true);
  });
}
