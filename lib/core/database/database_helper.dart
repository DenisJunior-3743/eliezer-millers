import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../constants/app_constants.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _db;

  Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, AppConstants.dbName);
    return await openDatabase(
      path,
      version: AppConstants.dbVersion,
      onCreate: _onCreate,
      onConfigure: _onConfigure,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    await _createTables(db);
    await _seedData(db);
  }

  Future<void> _createTables(Database db) async {
    // ── users ────────────────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        username TEXT UNIQUE,
        password_hash TEXT,
        first_name TEXT NOT NULL,
        last_name TEXT NOT NULL,
        other_name TEXT,
        gender TEXT NOT NULL DEFAULT 'male',
        address TEXT,
        phone TEXT NOT NULL UNIQUE,
        salary REAL DEFAULT 0,
        role TEXT NOT NULL DEFAULT 'outlet',
        outlet_id TEXT,
        photo_url TEXT,
        firebase_uid TEXT UNIQUE,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // ── outlets ──────────────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE outlets (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        location TEXT NOT NULL,
        manager_id TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // ── products ─────────────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE products (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        unit_type TEXT NOT NULL,
        is_packaged INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');

    // ── product_variants ─────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE product_variants (
        id TEXT PRIMARY KEY,
        product_id TEXT NOT NULL,
        size_kg REAL,
        label TEXT NOT NULL,
        current_price REAL NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (product_id) REFERENCES products(id)
      )
    ''');

    // ── inventory_movements ──────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE inventory_movements (
        id TEXT PRIMARY KEY,
        product_variant_id TEXT NOT NULL,
        location_type TEXT NOT NULL,
        location_id TEXT,
        movement_type TEXT NOT NULL,
        quantity REAL NOT NULL,
        reference_id TEXT,
        reference_type TEXT,
        notes TEXT,
        created_by TEXT NOT NULL,
        created_at TEXT NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (product_variant_id) REFERENCES product_variants(id),
        FOREIGN KEY (created_by) REFERENCES users(id)
      )
    ''');

    // ── raw_material_stock ───────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE raw_material_stock (
        id TEXT PRIMARY KEY,
        supplier_name TEXT,
        vehicle_plate TEXT,
        quantity_kg REAL NOT NULL,
        notes TEXT,
        recorded_by TEXT NOT NULL,
        created_at TEXT NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (recorded_by) REFERENCES users(id)
      )
    ''');

    // ── production_batches ───────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE production_batches (
        id TEXT PRIMARY KEY,
        batch_number TEXT NOT NULL UNIQUE,
        raw_material_used_kg REAL NOT NULL,
        total_flour_kg REAL,
        total_bran_kg REAL,
        notes TEXT,
        recorded_by TEXT NOT NULL,
        created_at TEXT NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (recorded_by) REFERENCES users(id)
      )
    ''');

    // ── production_batch_items ───────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE production_batch_items (
        id TEXT PRIMARY KEY,
        batch_id TEXT NOT NULL,
        product_variant_id TEXT NOT NULL,
        quantity REAL NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (batch_id) REFERENCES production_batches(id),
        FOREIGN KEY (product_variant_id) REFERENCES product_variants(id)
      )
    ''');

    // ── supplies ─────────────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE supplies (
        id TEXT PRIMARY KEY,
        outlet_id TEXT NOT NULL,
        dispatched_by TEXT NOT NULL,
        confirmed_by TEXT,
        status TEXT NOT NULL DEFAULT 'pending',
        dispatch_notes TEXT,
        confirm_notes TEXT,
        dispatched_at TEXT,
        confirmed_at TEXT,
        created_at TEXT NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (outlet_id) REFERENCES outlets(id),
        FOREIGN KEY (dispatched_by) REFERENCES users(id)
      )
    ''');

    // ── supply_items ─────────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE supply_items (
        id TEXT PRIMARY KEY,
        supply_id TEXT NOT NULL,
        product_variant_id TEXT NOT NULL,
        quantity REAL NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (supply_id) REFERENCES supplies(id),
        FOREIGN KEY (product_variant_id) REFERENCES product_variants(id)
      )
    ''');

    // ── customers ────────────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE customers (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        phone TEXT,
        address TEXT,
        outlet_id TEXT,
        created_at TEXT NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // ── sales ────────────────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE sales (
        id TEXT PRIMARY KEY,
        location_type TEXT NOT NULL,
        location_id TEXT,
        sale_type TEXT NOT NULL DEFAULT 'retail',
        customer_id TEXT,
        total_amount REAL NOT NULL DEFAULT 0,
        amount_paid REAL NOT NULL DEFAULT 0,
        balance REAL NOT NULL DEFAULT 0,
        is_credit INTEGER NOT NULL DEFAULT 0,
        served_by TEXT NOT NULL,
        created_at TEXT NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (served_by) REFERENCES users(id),
        FOREIGN KEY (customer_id) REFERENCES customers(id)
      )
    ''');

    // ── sale_items ───────────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE sale_items (
        id TEXT PRIMARY KEY,
        sale_id TEXT NOT NULL,
        product_variant_id TEXT NOT NULL,
        quantity REAL NOT NULL,
        unit_price REAL NOT NULL,
        subtotal REAL NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (sale_id) REFERENCES sales(id),
        FOREIGN KEY (product_variant_id) REFERENCES product_variants(id)
      )
    ''');

    // ── credit_accounts ──────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE credit_accounts (
        id TEXT PRIMARY KEY,
        customer_id TEXT NOT NULL UNIQUE,
        total_credit REAL NOT NULL DEFAULT 0,
        total_paid REAL NOT NULL DEFAULT 0,
        balance REAL NOT NULL DEFAULT 0,
        last_payment_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (customer_id) REFERENCES customers(id)
      )
    ''');

    // ── credit_payments ──────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE credit_payments (
        id TEXT PRIMARY KEY,
        credit_account_id TEXT NOT NULL,
        sale_id TEXT,
        amount REAL NOT NULL,
        notes TEXT,
        recorded_by TEXT NOT NULL,
        created_at TEXT NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (credit_account_id) REFERENCES credit_accounts(id),
        FOREIGN KEY (recorded_by) REFERENCES users(id)
      )
    ''');

    // ── grants ───────────────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE grants (
        id TEXT PRIMARY KEY,
        product_variant_id TEXT NOT NULL,
        quantity REAL NOT NULL,
        recipient TEXT,
        reason TEXT,
        location_type TEXT NOT NULL,
        location_id TEXT,
        granted_by TEXT NOT NULL,
        created_at TEXT NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (product_variant_id) REFERENCES product_variants(id),
        FOREIGN KEY (granted_by) REFERENCES users(id)
      )
    ''');

    // ── audit_logs ───────────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE audit_logs (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        action TEXT NOT NULL,
        module TEXT NOT NULL,
        description TEXT NOT NULL,
        metadata TEXT,
        created_at TEXT NOT NULL,
        last_updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // ── notifications_store ──────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE notifications_store (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        type TEXT,
        reference_id TEXT,
        event_key TEXT,
        payload_json TEXT,
        is_read INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    // ── Indexes ──────────────────────────────────────────────────────────────
    await db.execute('CREATE INDEX idx_movements_variant ON inventory_movements(product_variant_id)');
    await db.execute('CREATE INDEX idx_movements_location ON inventory_movements(location_type, location_id)');
    await db.execute('CREATE INDEX idx_sales_created ON sales(created_at)');
    await db.execute('CREATE INDEX idx_sales_location ON sales(location_type, location_id)');
    await db.execute('CREATE INDEX idx_supply_outlet ON supplies(outlet_id)');
    await db.execute('CREATE INDEX idx_supply_status ON supplies(status)');
    await db.execute('CREATE INDEX idx_raw_material_date ON raw_material_stock(created_at)');
    await db.execute('CREATE INDEX idx_production_date ON production_batches(created_at)');
    await db.execute('CREATE INDEX idx_unsynced_movements ON inventory_movements(is_synced)');
    await db.execute('CREATE UNIQUE INDEX idx_notifications_event_key ON notifications_store(event_key)');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      try {
        await db.execute('ALTER TABLE users ADD COLUMN username TEXT');
      } catch (_) {}
      try {
        await db.execute('ALTER TABLE users ADD COLUMN password_hash TEXT');
      } catch (_) {}
    }

    if (oldVersion < 3) {
      try {
        await db.execute('ALTER TABLE production_batch_items ADD COLUMN last_updated_at TEXT');
      } catch (_) {}
      try {
        await db.execute('ALTER TABLE production_batch_items ADD COLUMN is_synced INTEGER NOT NULL DEFAULT 0');
      } catch (_) {}
      try {
        final now = DateTime.now().toIso8601String();
        await db.execute(
          "UPDATE production_batch_items SET last_updated_at = COALESCE(last_updated_at, ?) WHERE last_updated_at IS NULL",
          [now],
        );
      } catch (_) {}
    }

    if (oldVersion < 4) {
      try {
        await db.execute('ALTER TABLE sale_items ADD COLUMN last_updated_at TEXT');
      } catch (_) {}
      try {
        await db.execute('ALTER TABLE sale_items ADD COLUMN is_synced INTEGER NOT NULL DEFAULT 0');
      } catch (_) {}
      try {
        final now = DateTime.now().toIso8601String();
        await db.execute(
          "UPDATE sale_items SET last_updated_at = COALESCE(last_updated_at, ?) WHERE last_updated_at IS NULL",
          [now],
        );
      } catch (_) {}
    }

    if (oldVersion < 5) {
      try {
        await db.execute('ALTER TABLE supply_items ADD COLUMN last_updated_at TEXT');
      } catch (_) {}
      try {
        await db.execute('ALTER TABLE supply_items ADD COLUMN is_synced INTEGER NOT NULL DEFAULT 0');
      } catch (_) {}
      try {
        final now = DateTime.now().toIso8601String();
        await db.execute(
          "UPDATE supply_items SET last_updated_at = COALESCE(last_updated_at, ?) WHERE last_updated_at IS NULL",
          [now],
        );
      } catch (_) {}
    }

    if (oldVersion < 6) {
      try {
        await db.execute('ALTER TABLE notifications_store ADD COLUMN event_key TEXT');
      } catch (_) {}
      try {
        await db.execute('ALTER TABLE notifications_store ADD COLUMN payload_json TEXT');
      } catch (_) {}
      try {
        await db.execute('UPDATE notifications_store SET event_key = COALESCE(event_key, id) WHERE event_key IS NULL');
      } catch (_) {}
      try {
        await db.execute('CREATE UNIQUE INDEX idx_notifications_event_key ON notifications_store(event_key)');
      } catch (_) {}
    }
  }

  Future<void> _seedData(Database db) async {
    final now = DateTime.now().toIso8601String();

    // Seed Products
    await db.insert('products', {
      'id': 'prod_flour',
      'name': 'Maize Flour',
      'unit_type': 'kg',
      'is_packaged': 1,
      'created_at': now,
    });
    await db.insert('products', {
      'id': 'prod_bran',
      'name': 'Maize Bran',
      'unit_type': 'kg',
      'is_packaged': 0,
      'created_at': now,
    });

    // Seed Product Variants — Flour
    final flourVariants = [
      {'id': 'var_flour_5', 'label': '5kg Bag', 'size_kg': 5.0, 'price': 15000.0},
      {'id': 'var_flour_10', 'label': '10kg Bag', 'size_kg': 10.0, 'price': 29000.0},
      {'id': 'var_flour_25', 'label': '25kg Bag', 'size_kg': 25.0, 'price': 70000.0},
      {'id': 'var_flour_50', 'label': '50kg Bag', 'size_kg': 50.0, 'price': 135000.0},
    ];
    for (final v in flourVariants) {
      await db.insert('product_variants', {
        'id': v['id'],
        'product_id': 'prod_flour',
        'size_kg': v['size_kg'],
        'label': v['label'],
        'current_price': v['price'],
        'created_at': now,
        'updated_at': now,
        'last_updated_at': now,
        'is_synced': 0,
      });
    }

    // Seed Product Variants — Bran (loose / per kg)
    await db.insert('product_variants', {
      'id': 'var_bran_loose',
      'product_id': 'prod_bran',
      'size_kg': null,
      'label': 'Bran (per kg)',
      'current_price': 500.0,
      'created_at': now,
      'updated_at': now,
      'last_updated_at': now,
      'is_synced': 0,
    });
  }

  // ── Generic Helpers ────────────────────────────────────────────────────────

  Future<int> insert(String table, Map<String, dynamic> values) async {
    final db = await database;
    return await db.insert(table, values, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<dynamic>? whereArgs,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    final db = await database;
    return await db.query(
      table,
      distinct: distinct,
      columns: columns,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
      limit: limit,
      offset: offset,
    );
  }

  Future<int> update(String table, Map<String, dynamic> values, String where, List<dynamic> whereArgs) async {
    final db = await database;
    return await db.update(table, values, where: where, whereArgs: whereArgs);
  }

  Future<int> delete(String table, String where, List<dynamic> whereArgs) async {
    final db = await database;
    return await db.delete(table, where: where, whereArgs: whereArgs);
  }

  Future<List<Map<String, dynamic>>> rawQuery(String sql, [List<dynamic>? args]) async {
    final db = await database;
    return await db.rawQuery(sql, args);
  }

  /// Execute multiple operations in a single atomic transaction.
  Future<T> transaction<T>(Future<T> Function(Transaction txn) action) async {
    final db = await database;
    return await db.transaction(action);
  }
}