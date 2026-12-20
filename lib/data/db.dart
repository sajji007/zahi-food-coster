import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// SQLite database. Money and quantities are stored as TEXT decimals so no
/// floating point rounding ever touches them.
class AppDb {
  static const int schemaVersion = 2;
  static const String fileName = 'zahi_food_coster.db';

  /// Tables in dependency order (used by backup / restore).
  static const List<String> tables = [
    'businesses',
    'business_settings',
    'categories',
    'ingredients',
    'ingredient_conversions',
    'ingredient_purchases',
    'packaging',
    'packaging_purchases',
    'pizza_sizes',
    'pizza_flavours',
    'recipes',
    'recipe_items',
    'recipe_packaging',
    'recipe_extras',
    'recipe_snapshots',
    'price_changes',
    'price_impacts',
    'wastage_records',
    'activity_log',
    'quick_costs',
    'quick_cost_items',
  ];

  static Future<Database> open({String? path, DatabaseFactory? factory, int? version}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), fileName);
    return f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: version ?? schemaVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, v) async {
          await _migrate(db, 0, v);
        },
        onUpgrade: (db, oldV, newV) async {
          await _migrate(db, oldV, newV);
        },
      ),
    );
  }

  /// Migrations run step by step; never edit an old step, add a new one.
  static Future<void> _migrate(Database db, int from, int to) async {
    final batch = db.batch();
    if (from < 1 && to >= 1) {
      for (final s in _v1) {
        batch.execute(s);
      }
    }
    if (from < 2 && to >= 2) {
      for (final s in _v2) {
        batch.execute(s);
      }
    }
    await batch.commit(noResult: true);
  }

  static const List<String> _v1 = [
    '''CREATE TABLE businesses(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      owner TEXT DEFAULT '',
      phone TEXT DEFAULT '',
      address TEXT DEFAULT '',
      currency TEXT DEFAULT 'PKR',
      created_at TEXT NOT NULL
    )''',
    '''CREATE TABLE business_settings(
      business_id INTEGER NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
      key TEXT NOT NULL,
      value TEXT,
      PRIMARY KEY(business_id, key)
    )''',
    '''CREATE TABLE categories(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_id INTEGER NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
      type TEXT NOT NULL,
      name TEXT NOT NULL
    )''',
    '''CREATE TABLE ingredients(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_id INTEGER NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
      name TEXT NOT NULL,
      category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
      brand TEXT DEFAULT '',
      supplier TEXT DEFAULT '',
      base_unit TEXT NOT NULL DEFAULT 'g',
      purchase_date TEXT,
      purchase_qty TEXT,
      purchase_unit TEXT NOT NULL DEFAULT 'kg',
      purchase_price TEXT,
      usable_qty TEXT,
      previous_price TEXT,
      notes TEXT DEFAULT '',
      image_path TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
    '''CREATE TABLE ingredient_conversions(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      ingredient_id INTEGER NOT NULL REFERENCES ingredients(id) ON DELETE CASCADE,
      unit TEXT NOT NULL,
      factor TEXT NOT NULL
    )''',
    '''CREATE TABLE ingredient_purchases(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_id INTEGER NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
      ingredient_id INTEGER REFERENCES ingredients(id) ON DELETE SET NULL,
      ingredient_name TEXT NOT NULL,
      date TEXT NOT NULL,
      qty TEXT,
      unit TEXT,
      price TEXT,
      usable_qty TEXT,
      unit_cost TEXT,
      base_unit TEXT,
      supplier TEXT DEFAULT '',
      brand TEXT DEFAULT '',
      notes TEXT DEFAULT ''
    )''',
    '''CREATE TABLE packaging(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_id INTEGER NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
      name TEXT NOT NULL,
      category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
      purchase_qty TEXT,
      purchase_price TEXT,
      previous_price TEXT,
      supplier TEXT DEFAULT '',
      notes TEXT DEFAULT '',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
    '''CREATE TABLE packaging_purchases(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_id INTEGER NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
      packaging_id INTEGER REFERENCES packaging(id) ON DELETE SET NULL,
      packaging_name TEXT NOT NULL,
      date TEXT NOT NULL,
      qty TEXT,
      price TEXT,
      unit_cost TEXT
    )''',
    '''CREATE TABLE pizza_sizes(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_id INTEGER NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
      name TEXT NOT NULL,
      inches TEXT NOT NULL,
      dough_g TEXT NOT NULL,
      sort INTEGER DEFAULT 0
    )''',
    '''CREATE TABLE pizza_flavours(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_id INTEGER NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
      name TEXT NOT NULL,
      notes TEXT DEFAULT '',
      created_at TEXT NOT NULL
    )''',
    '''CREATE TABLE recipes(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_id INTEGER NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
      name TEXT NOT NULL,
      category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
      image_path TEXT,
      size_label TEXT DEFAULT '',
      output_qty TEXT NOT NULL DEFAULT '1',
      output_unit TEXT NOT NULL DEFAULT 'pc',
      servings TEXT NOT NULL DEFAULT '1',
      instructions TEXT DEFAULT '',
      selling_price TEXT,
      target_pct TEXT,
      parent_id INTEGER REFERENCES recipes(id) ON DELETE SET NULL,
      pizza_flavour_id INTEGER REFERENCES pizza_flavours(id) ON DELETE CASCADE,
      pizza_size_id INTEGER REFERENCES pizza_sizes(id) ON DELETE SET NULL,
      is_sub_recipe INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
    '''CREATE TABLE recipe_items(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      recipe_id INTEGER NOT NULL REFERENCES recipes(id) ON DELETE CASCADE,
      type TEXT NOT NULL,
      ref_id INTEGER NOT NULL,
      qty TEXT NOT NULL,
      unit TEXT NOT NULL,
      sort INTEGER DEFAULT 0
    )''',
    '''CREATE TABLE recipe_packaging(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      recipe_id INTEGER NOT NULL REFERENCES recipes(id) ON DELETE CASCADE,
      packaging_id INTEGER NOT NULL,
      qty TEXT NOT NULL
    )''',
    '''CREATE TABLE recipe_extras(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      recipe_id INTEGER NOT NULL REFERENCES recipes(id) ON DELETE CASCADE,
      kind TEXT NOT NULL,
      label TEXT DEFAULT '',
      amount TEXT NOT NULL
    )''',
    '''CREATE TABLE recipe_snapshots(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_id INTEGER NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
      recipe_id INTEGER,
      recipe_name TEXT NOT NULL,
      category TEXT DEFAULT '',
      at TEXT NOT NULL,
      reason TEXT DEFAULT '',
      food_cost TEXT NOT NULL,
      packaging_cost TEXT NOT NULL,
      other_cost TEXT NOT NULL,
      total_cost TEXT NOT NULL,
      selling_price TEXT,
      food_cost_pct TEXT,
      complete INTEGER NOT NULL DEFAULT 1,
      detail TEXT
    )''',
    '''CREATE TABLE price_changes(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_id INTEGER NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
      item_type TEXT NOT NULL,
      item_id INTEGER,
      item_name TEXT NOT NULL,
      at TEXT NOT NULL,
      old_price TEXT,
      new_price TEXT,
      old_unit_cost TEXT,
      new_unit_cost TEXT,
      unit_label TEXT DEFAULT ''
    )''',
    '''CREATE TABLE price_impacts(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      change_id INTEGER NOT NULL REFERENCES price_changes(id) ON DELETE CASCADE,
      recipe_id INTEGER,
      recipe_name TEXT NOT NULL,
      old_cost TEXT NOT NULL,
      new_cost TEXT NOT NULL,
      selling_price TEXT,
      target_pct TEXT
    )''',
    '''CREATE TABLE wastage_records(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_id INTEGER NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
      ingredient_id INTEGER REFERENCES ingredients(id) ON DELETE SET NULL,
      item_name TEXT NOT NULL,
      date TEXT NOT NULL,
      purchased_qty TEXT NOT NULL,
      usable_qty TEXT NOT NULL,
      unit TEXT NOT NULL,
      total_cost TEXT,
      notes TEXT DEFAULT ''
    )''',
    '''CREATE TABLE activity_log(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_id INTEGER NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
      at TEXT NOT NULL,
      kind TEXT NOT NULL,
      text TEXT NOT NULL
    )''',
    'CREATE INDEX idx_ing_bus ON ingredients(business_id)',
    'CREATE INDEX idx_rec_bus ON recipes(business_id)',
    'CREATE INDEX idx_items_rec ON recipe_items(recipe_id)',
    'CREATE INDEX idx_snap_bus ON recipe_snapshots(business_id, at)',
    'CREATE INDEX idx_pc_bus ON price_changes(business_id, at)',
  ];

  /// v2: Quick Cost Calculator (item name + typed ingredient prices).
  static const List<String> _v2 = [
    '''CREATE TABLE quick_costs(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_id INTEGER NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
      name TEXT NOT NULL,
      selling_price TEXT,
      notes TEXT DEFAULT '',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
    '''CREATE TABLE quick_cost_items(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      quick_cost_id INTEGER NOT NULL REFERENCES quick_costs(id) ON DELETE CASCADE,
      name TEXT NOT NULL,
      amount TEXT NOT NULL,
      sort INTEGER DEFAULT 0
    )''',
    'CREATE INDEX idx_qc_bus ON quick_costs(business_id)',
  ];
}
