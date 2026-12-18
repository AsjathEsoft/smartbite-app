import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

/// Manages the local SQLite database (`smartbite_customer_local.db`) for SmartBite Customer.
/// Stores cached categories, products (including discount metadata), local cart items,
/// favourites, and cached order history. Never stores passwords or raw session tokens.
class CustomerLocalDatabase {
  CustomerLocalDatabase();

  static const String databaseName = 'smartbite_customer_local.db';
  static const int databaseVersion = 3;

  Database? _database;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _database = await _openDatabase();
    return _database!;
  }

  Future<Database> _openDatabase() async {
    final dbFolder = await getDatabasesPath();
    final dbPath = path.join(dbFolder, databaseName);

    return openDatabase(
      dbPath,
      version: databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createTables,
      onUpgrade: _upgradeTables,
    );
  }

  Future<void> _createTables(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS cached_categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        image_ref TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS cached_products (
        id TEXT PRIMARY KEY,
        category_id TEXT NOT NULL,
        category_name TEXT NOT NULL DEFAULT '',
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        price_cents INTEGER NOT NULL DEFAULT 0,
        original_price_cents INTEGER NOT NULL DEFAULT 0,
        discount_enabled INTEGER NOT NULL DEFAULT 0,
        discount_percentage INTEGER NOT NULL DEFAULT 0,
        offer_start_date TEXT,
        offer_end_date TEXT,
        offer_active INTEGER NOT NULL DEFAULT 0,
        discount_amount_cents INTEGER NOT NULL DEFAULT 0,
        effective_price_cents INTEGER NOT NULL DEFAULT 0,
        image_ref TEXT,
        is_available INTEGER NOT NULL DEFAULT 1,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_cart_items (
        id TEXT PRIMARY KEY,
        customer_id TEXT NOT NULL,
        product_id TEXT NOT NULL,
        product_name TEXT NOT NULL,
        unit_price_cents INTEGER NOT NULL DEFAULT 0,
        original_price_cents INTEGER NOT NULL DEFAULT 0,
        discount_percentage INTEGER NOT NULL DEFAULT 0,
        image_ref TEXT,
        quantity INTEGER NOT NULL DEFAULT 1,
        updated_at TEXT NOT NULL,
        UNIQUE (customer_id, product_id)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_local_cart_customer ON local_cart_items(customer_id)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS cached_favourites (
        customer_id TEXT NOT NULL,
        product_id TEXT NOT NULL,
        created_at TEXT NOT NULL,
        PRIMARY KEY (customer_id, product_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS pending_favourite_changes (
        customer_id TEXT NOT NULL,
        product_id TEXT NOT NULL,
        is_favourite INTEGER NOT NULL,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (customer_id, product_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS cached_orders (
        id TEXT PRIMARY KEY,
        customer_id TEXT NOT NULL,
        order_reference TEXT NOT NULL,
        order_status TEXT NOT NULL,
        payment_status TEXT NOT NULL,
        total_cents INTEGER NOT NULL DEFAULT 0,
        delivery_address_snapshot TEXT NOT NULL,
        items_json TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_cached_orders_customer ON cached_orders(customer_id, created_at)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS cache_meta (
        meta_key TEXT PRIMARY KEY,
        meta_value TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    final exists = cols.any((row) => row['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  Future<void> _upgradeTables(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS pending_favourite_changes (
          customer_id TEXT NOT NULL,
          product_id TEXT NOT NULL,
          is_favourite INTEGER NOT NULL,
          updated_at TEXT NOT NULL,
          PRIMARY KEY (customer_id, product_id)
        )
      ''');
    }
    if (oldVersion < 2) {
      await _addColumnIfMissing(
        db,
        'cached_products',
        'original_price_cents',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        'cached_products',
        'discount_enabled',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        'cached_products',
        'discount_percentage',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        'cached_products',
        'offer_start_date',
        'TEXT',
      );
      await _addColumnIfMissing(
        db,
        'cached_products',
        'offer_end_date',
        'TEXT',
      );
      await _addColumnIfMissing(
        db,
        'cached_products',
        'offer_active',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        'cached_products',
        'discount_amount_cents',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        'cached_products',
        'effective_price_cents',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        'UPDATE cached_products SET original_price_cents = price_cents WHERE original_price_cents = 0',
      );
      await db.execute(
        'UPDATE cached_products SET effective_price_cents = price_cents WHERE effective_price_cents = 0',
      );

      await _addColumnIfMissing(
        db,
        'local_cart_items',
        'original_price_cents',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        'local_cart_items',
        'discount_percentage',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        'UPDATE local_cart_items SET original_price_cents = unit_price_cents WHERE original_price_cents = 0',
      );
    }
  }

  Future<int> insertRow(String table, Map<String, Object?> values) async {
    final db = await database;
    return db.insert(
      table,
      values,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, Object?>>> queryRows(
    String table, {
    String? where,
    List<Object?>? whereArgs,
    String? orderBy,
  }) async {
    final db = await database;
    return db.query(
      table,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
    );
  }

  Future<int> updateRows(
    String table,
    Map<String, Object?> values, {
    required String where,
    required List<Object?> whereArgs,
  }) async {
    final db = await database;
    return db.update(table, values, where: where, whereArgs: whereArgs);
  }

  Future<int> deleteRows(
    String table, {
    required String where,
    required List<Object?> whereArgs,
  }) async {
    final db = await database;
    return db.delete(table, where: where, whereArgs: whereArgs);
  }

  Future<T> runInTransaction<T>(
    Future<T> Function(Transaction txn) action,
  ) async {
    final db = await database;
    return db.transaction(action);
  }

  Future<void> clearAllCachedData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('cached_categories');
      await txn.delete('cached_products');
      await txn.delete('local_cart_items');
      await txn.delete('cached_favourites');
      await txn.delete('pending_favourite_changes');
      await txn.delete('cached_orders');
      await txn.delete('cache_meta');
    });
  }

  Future<void> close() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
      _database = null;
    }
  }
}
