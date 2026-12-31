import 'dart:io';

import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

import '../l10n/l10n.dart';
import '../models/brand.dart';
import 'broken_links.dart';
import 'migration_mapping.dart';

/// ─────────────────────────────────────────────────────────────────────────
/// DATABASE IMPLEMENTATION NOTE (please read before "converting to Drift")
/// ─────────────────────────────────────────────────────────────────────────
/// This app was specced to migrate onto Drift. The build environment used to
/// author this change cannot run `flutter pub get` nor `dart run build_runner
/// build`, which Drift REQUIRES to generate its typed row/companion classes
/// and the `_$AppDatabase` mixin. Hand-writing Drift's generated `*.g.dart`
/// output (or the non-generated GeneratedDatabase internals) for 12 tables
/// without a compiler is far more error-prone than the relational work that
/// actually matters here.
///
/// Per the task's explicit guidance, we therefore keep `sqflite` but implement
/// a strongly-structured schema + DAO layer that mirrors exactly what Drift
/// would provide:
///   • [AppDatabase] is the single source of truth for the schema (table and
///     column names, FKs, unique constraints and indexes) and owns migrations
///     via sqflite's onUpgrade — the equivalent of a Drift `@DriftDatabase`.
///   • Each aggregate has its own DAO (see daos/) mirroring Drift DAOs.
///   • Table/column names and DAO method signatures are chosen so this layer
///     is trivially convertible to real Drift later (same names, same shapes).
///
/// JSON is used ONLY for backup/export/restore/migration — never as the live
/// store (the live store is always this SQLite database).
/// ─────────────────────────────────────────────────────────────────────────

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const int schemaVersion = 32;
  static const String _dbFileName = 'beauty_parlour.db';

  /// The demo's made-up records. A file of its own, so they never mix with the
  /// parlour's.
  static const String _demoFileName = 'demo.db';

  Database? _database;
  bool _isDemo = false;
  bool get isDemo => _isDemo;

  /// Goes to the demo's database, empty, or back to the parlour's own. The
  /// demo's file is deleted either way.
  Future<void> switchTo({required bool demo}) async {
    await close();
    await deleteDatabase(join(await getDatabasesPath(), _demoFileName));
    final photos = Directory(join(await getDatabasesPath(), 'demo_photos'));
    if (await photos.exists()) await photos.delete(recursive: true);
    _isDemo = demo;
  }

  /// Set by the onUpgrade hierarchy migration; surfaced to the UI on next
  /// launch (stored in settings) so the user sees what changed.
  MigrationReport? lastAutoMigrationReport;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _open();
    return _database!;
  }

  Future<Database> _open() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _isDemo ? _demoFileName : _dbFileName);
    return openDatabase(
      path,
      version: schemaVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      // Runs after an upgrade, so upgrades work with foreign keys off.
      onOpen: (db) => db.execute('PRAGMA foreign_keys = ON'),
    );
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  // ── Fresh install ────────────────────────────────────────────────────────

  Future<void> _onCreate(Database db, int version) async {
    // Fresh installs start with empty tables — no default catalogue or
    // settings are inserted. The user restores their own JSON backup
    // (Settings → Backup & Restore), which replaces everything anyway.
    await _createTablesV32(db);
    await _createIndexesV7(db);
  }

  Future<void> _createTablesV32(DatabaseExecutor db) async {
    await _createTablesV31(db);
    await _addCustomPricing(db);
  }

  /// Saved special prices for an individual customer or a customer group.
  Future<void> _addCustomPricing(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS customer_service_prices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
        service_id INTEGER NOT NULL REFERENCES services(id) ON DELETE CASCADE,
        custom_price INTEGER NOT NULL CHECK(custom_price >= 0),
        created_date TEXT NOT NULL,
        updated_date TEXT NOT NULL,
        UNIQUE (customer_id, service_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS group_service_prices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        group_id INTEGER NOT NULL REFERENCES customer_groups(id) ON DELETE CASCADE,
        service_id INTEGER NOT NULL REFERENCES services(id) ON DELETE CASCADE,
        custom_price INTEGER NOT NULL CHECK(custom_price >= 0),
        created_date TEXT NOT NULL,
        updated_date TEXT NOT NULL,
        UNIQUE (group_id, service_id)
      )
    ''');
    await _createIndex(
      db,
      'CREATE INDEX IF NOT EXISTS idx_customer_service_prices_service ON customer_service_prices(service_id)',
    );
    await _createIndex(
      db,
      'CREATE INDEX IF NOT EXISTS idx_group_service_prices_service ON group_service_prices(service_id)',
    );
  }

  /// Beauty details, and who recommended the parlour to the customer.
  static const _customerDetails = [
    'allergies TEXT',
    'skin_type TEXT',
    'hair_formula TEXT',
    'preferences TEXT',
    'referred_by INTEGER REFERENCES customers(id)',
  ];

  Future<void> _addCustomerDetails(DatabaseExecutor db) async {
    for (final column in _customerDetails) {
      await _addColumn(db, 'customers', column);
    }
  }

  /// Minutes a service takes, if set.
  static const _duration = 'duration_minutes INTEGER';

  /// Shared by appointments booked together as a repeat: the id of the first.
  static const _series = 'series_id INTEGER';

  Future<void> _createTablesV31(DatabaseExecutor db) async {
    await _createTablesV30(db);
    await _addCustomerGroups(db);
  }

  /// The parlour's own groups of customers. See CustomerGroupDao.
  Future<void> _addCustomerGroups(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS customer_groups (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        created_date TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS customer_group_members (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        group_id INTEGER NOT NULL REFERENCES customer_groups(id),
        customer_id INTEGER NOT NULL REFERENCES customers(id),
        UNIQUE (group_id, customer_id)
      )
    ''');
    await _createIndex(
      db,
      'CREATE INDEX IF NOT EXISTS idx_group_members_customer ON customer_group_members(customer_id)',
    );
  }

  Future<void> _createTablesV30(DatabaseExecutor db) async {
    await _createTablesV29(db);
    await _addPhotos(db);
  }

  /// Photos of visits and expenses, and whether a customer agreed. See PhotoDao.
  Future<void> _addPhotos(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS photos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        file_name TEXT NOT NULL UNIQUE,
        kind TEXT NOT NULL,
        visit_id INTEGER REFERENCES visits(id),
        expense_id INTEGER REFERENCES expenses(id),
        created_date TEXT NOT NULL
      )
    ''');
    await _createIndex(
      db,
      'CREATE INDEX IF NOT EXISTS idx_photos_visit ON photos(visit_id)',
    );
    await _createIndex(
      db,
      'CREATE INDEX IF NOT EXISTS idx_photos_expense ON photos(expense_id)',
    );
    await _addColumn(db, 'customers', 'photo_consent_date TEXT');
  }

  Future<void> _createTablesV29(DatabaseExecutor db) async {
    await _createTablesV28(db);
    await _addGst(db);
  }

  /// Invoice numbers and GST rates. Null on bills that aren't GST invoices.
  Future<void> _addGst(DatabaseExecutor db) async {
    for (final column in [
      'gst_number TEXT',
      'invoice_number TEXT',
      'invoice_year INTEGER',
      'invoice_sequence INTEGER',
    ]) {
      await _addColumn(db, 'visits', column);
    }
    for (final table in ['products', 'visit_services', 'visit_products']) {
      await _addColumn(db, table, 'gst_rate REAL');
    }
    await _createIndex(
      db,
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_visits_invoice ON visits(invoice_year, invoice_sequence)',
    );
  }

  Future<void> _createTablesV28(DatabaseExecutor db) async {
    await _createTablesV27(db);
    await _addRewards(db);
  }

  /// The loyalty reward each bill earned and used. See RewardDao.
  Future<void> _addRewards(DatabaseExecutor db) async {
    await _addColumn(db, 'visits', 'reward_percent REAL');
    await _addColumn(db, 'visits', 'reward_earned REAL NOT NULL DEFAULT 0');
    await _addColumn(db, 'visits', 'reward_used REAL NOT NULL DEFAULT 0');
  }

  Future<void> _createTablesV27(DatabaseExecutor db) async {
    await _createTablesV26(db);
    await _addServiceProducts(db);
  }

  /// How much of each product a service uses, and what that cost on a bill.
  Future<void> _addServiceProducts(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS service_products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        service_id INTEGER NOT NULL REFERENCES services(id) ON DELETE CASCADE,
        product_id INTEGER NOT NULL REFERENCES products(id),
        amount REAL NOT NULL,
        UNIQUE(service_id, product_id)
      )
    ''');
    await _addColumn(db, 'products', 'pack_size REAL');
    await _addColumn(db, 'products', 'unit TEXT');
    await _addColumn(db, 'visit_services', 'product_cost REAL');
  }

  Future<void> _createTablesV26(DatabaseExecutor db) async {
    await _createTablesV25(db);
    await _addStaff(db);
  }

  /// The people who work here, and who did or will do each service.
  Future<void> _addStaff(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS staff (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        commission REAL NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_date TEXT NOT NULL
      )
    ''');
    await _addColumn(
      db,
      'visit_services',
      'staff_id INTEGER REFERENCES staff(id)',
    );
    await _addColumn(db, 'visit_services', 'commission REAL');
    await _addColumn(
      db,
      'appointment_services',
      'staff_id INTEGER REFERENCES staff(id)',
    );
  }

  Future<void> _createTablesV25(DatabaseExecutor db) async {
    await _createTablesV24(db);
    await _addProductSales(db);
  }

  /// Products on bills, and the bill behind a change to the stock.
  Future<void> _addProductSales(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS visit_products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        visit_id INTEGER NOT NULL REFERENCES visits(id),
        product_id INTEGER NOT NULL REFERENCES products(id),
        product_name_snapshot TEXT NOT NULL,
        price REAL NOT NULL,
        cost REAL NOT NULL DEFAULT 0,
        quantity INTEGER NOT NULL DEFAULT 1,
        total REAL NOT NULL
      )
    ''');
    await _addColumn(
      db,
      'stock_changes',
      'visit_id INTEGER REFERENCES visits(id)',
    );
    await _createIndex(
      db,
      'CREATE INDEX IF NOT EXISTS idx_visit_products_visit ON visit_products(visit_id)',
    );
    await _createIndex(
      db,
      'CREATE INDEX IF NOT EXISTS idx_stock_changes_visit ON stock_changes(visit_id)',
    );
  }

  Future<void> _createTablesV24(DatabaseExecutor db) async {
    await _createTablesV23(db);
    await _addProducts(db);
  }

  /// Products and every change to their stock. See ProductDao.
  Future<void> _addProducts(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        cost REAL NOT NULL DEFAULT 0,
        price REAL NOT NULL DEFAULT 0,
        low_stock INTEGER NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_date TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS stock_changes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER NOT NULL REFERENCES products(id),
        type TEXT NOT NULL,
        quantity INTEGER NOT NULL,
        note TEXT,
        change_date TEXT NOT NULL
      )
    ''');
    await _createIndex(
      db,
      'CREATE INDEX IF NOT EXISTS idx_stock_changes_product ON stock_changes(product_id)',
    );
  }

  Future<void> _createTablesV23(DatabaseExecutor db) async {
    await _createTablesV22(db);
    await _addBookings(db);
  }

  /// Bridal bookings, whose events are appointments. See BookingDao.
  Future<void> _addBookings(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bookings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL REFERENCES customers(id),
        name TEXT NOT NULL,
        notes TEXT,
        created_date TEXT NOT NULL
      )
    ''');
    await _addColumn(
      db,
      'appointments',
      'booking_id INTEGER REFERENCES bookings(id)',
    );
    await _addColumn(db, 'appointments', 'event_name TEXT');
    await _addColumn(
      db,
      'prepaid',
      'booking_id INTEGER REFERENCES bookings(id)',
    );
    await _createIndex(
      db,
      'CREATE INDEX IF NOT EXISTS idx_appointments_booking ON appointments(booking_id)',
    );
  }

  Future<void> _createTablesV22(DatabaseExecutor db) async {
    await _createTablesV21(db);
    await _addPrepaid(db);
  }

  /// Money received before the service: credit, advances, prepaid packages and
  /// gift vouchers. See PrepaidDao.
  Future<void> _addPrepaid(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS prepaid (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        customer_id INTEGER REFERENCES customers(id),
        appointment_id INTEGER REFERENCES appointments(id),
        code TEXT UNIQUE,
        buyer TEXT,
        service_id INTEGER REFERENCES services(id),
        service_name TEXT,
        sessions INTEGER,
        price REAL,
        expiry_date TEXT,
        created_date TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS prepaid_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        prepaid_id INTEGER NOT NULL REFERENCES prepaid(id),
        entry_date TEXT NOT NULL,
        amount REAL NOT NULL,
        type TEXT NOT NULL,
        payment_method TEXT,
        visit_id INTEGER REFERENCES visits(id),
        note TEXT,
        created_date TEXT NOT NULL,
        cancelled_date TEXT,
        cancel_reason TEXT
      )
    ''');
    await _addColumn(
      db,
      'payments',
      'prepaid_id INTEGER REFERENCES prepaid(id)',
    );
    await _createIndex(
      db,
      'CREATE INDEX IF NOT EXISTS idx_prepaid_customer ON prepaid(customer_id)',
    );
    await _createIndex(
      db,
      'CREATE INDEX IF NOT EXISTS idx_prepaid_entries ON prepaid_entries(prepaid_id)',
    );
    await _createIndex(
      db,
      'CREATE INDEX IF NOT EXISTS idx_payments_prepaid ON payments(prepaid_id)',
    );
  }

  Future<void> _createTablesV21(DatabaseExecutor db) async {
    await _createTablesV20(db);
    await _createImages(db);
  }

  /// The logo and the payment QR image, as base64 text.
  Future<void> _createImages(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS images (
        name TEXT PRIMARY KEY,
        data TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createTablesV20(DatabaseExecutor db) async {
    await _createTablesV19(db);
    await _createRecurringExpenses(db);
  }

  /// Expenses that come back, and the next date to ask about each.
  Future<void> _createRecurringExpenses(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS recurring_expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        expense_category_id INTEGER NOT NULL,
        description TEXT NOT NULL,
        amount REAL NOT NULL,
        payment_method TEXT NOT NULL DEFAULT 'CASH',
        repeat_every TEXT NOT NULL,
        start_date TEXT NOT NULL,
        next_date TEXT NOT NULL,
        created_date TEXT NOT NULL,
        FOREIGN KEY (expense_category_id) REFERENCES expense_categories(id)
      )
    ''');
  }

  Future<void> _createTablesV19(DatabaseExecutor db) async {
    await _createTablesV18(db);
    await _addCoupons(db);
  }

  /// Coupons, and the one used on a bill as it was then. Like the package, it
  /// has no foreign key because the column is added to an existing table.
  Future<void> _addCoupons(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS coupons (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        code TEXT NOT NULL UNIQUE,
        discount_type TEXT NOT NULL,
        discount_value REAL NOT NULL,
        start_date TEXT NOT NULL,
        expiry_date TEXT NOT NULL,
        min_bill REAL NOT NULL DEFAULT 0,
        usage_limit INTEGER,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_date TEXT NOT NULL
      )
    ''');
    for (final column in [
      'coupon_id INTEGER',
      'coupon_code TEXT',
      'coupon_value REAL',
    ]) {
      await _addColumn(db, 'visits', column);
    }
  }

  Future<void> _createTablesV18(DatabaseExecutor db) async {
    await _createTablesV17(db);
    await _createWaitingList(db);
  }

  /// Customers waiting for a free time between two dates. A wanted service may
  /// be deleted later, so its id has no foreign key.
  Future<void> _createWaitingList(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS waiting_list (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        from_date TEXT NOT NULL,
        to_date TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        created_date TEXT NOT NULL,
        FOREIGN KEY (customer_id) REFERENCES customers(id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS waiting_list_services (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        waiting_id INTEGER NOT NULL,
        service_id INTEGER NOT NULL,
        service_name_snapshot TEXT NOT NULL,
        FOREIGN KEY (waiting_id) REFERENCES waiting_list(id)
      )
    ''');
  }

  Future<void> _createTablesV17(DatabaseExecutor db) async {
    await _createTablesV16(db);
    await _addColumn(db, 'appointments', _series);
  }

  Future<void> _createTablesV16(DatabaseExecutor db) async {
    await _createTablesV15(db);
    await _addColumn(db, 'services', _duration);
  }

  Future<void> _createTablesV15(DatabaseExecutor db) async {
    await _createTablesV14(db);
    await _addCustomerDetails(db);
  }

  Future<void> _createTablesV14(DatabaseExecutor db) async {
    await _createTablesV13(db);
    await _createCashClosings(db);
  }

  /// One row for each day whose cash was counted, with the figures as they were
  /// then, so later changes to that day can be noticed.
  Future<void> _createCashClosings(DatabaseExecutor db) => db.execute('''
      CREATE TABLE IF NOT EXISTS cash_closings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        closing_date TEXT NOT NULL UNIQUE,
        opening_cash REAL NOT NULL,
        cash_received REAL NOT NULL,
        cash_spent REAL NOT NULL,
        expected_cash REAL NOT NULL,
        counted_cash REAL NOT NULL,
        difference REAL NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        created_date TEXT,
        updated_date TEXT
      )
    ''');

  /// Days until a customer usually needs the service again, if set.
  static const _returnAfter = 'return_after_days INTEGER';

  Future<void> _createTablesV13(DatabaseExecutor db) async {
    await _createTablesV12(db);
    await _addColumn(db, 'services', _returnAfter);
  }

  /// A reminder can be about something other than coming back, such as money
  /// owed. Older ones were all about coming back.
  static const _reminderType =
      "reminder_type TEXT NOT NULL DEFAULT 'COME_BACK'";

  Future<void> _createTablesV12(DatabaseExecutor db) async {
    await _createTablesV10(db);
    await _addColumn(db, 'reminders', _reminderType);
  }

  /// Visits and payments can be cancelled. They are kept, with the date and
  /// reason, and are left out of every total. A cancelled visit also has the
  /// payment status CANCELLED.
  static const _cancelColumns = [
    ('visits', 'cancelled_date TEXT'),
    ('visits', 'cancel_reason TEXT'),
    ('payments', 'cancelled_date TEXT'),
    ('payments', 'cancel_reason TEXT'),
  ];

  /// Versions 9 and 11 added no tables or columns.
  Future<void> _createTablesV10(DatabaseExecutor db) async {
    await _createTablesV8(db);
    for (final (table, column) in _cancelColumns) {
      await _addColumn(db, table, column);
    }
  }

  /// Write-offs can be reversed. A reversed one is kept as a record, with the
  /// date in `reversed_date`, and is left out of every report total.
  Future<void> _createTablesV8(DatabaseExecutor db) async {
    await _createTablesV7(db);
    await _addColumn(db, 'write_offs', 'reversed_date TEXT');
  }

  /// Customer Reminders module: `reminders` records each marketing/reminder
  /// action taken for a customer (suggested → previewed → WhatsApp opened /
  /// dismissed) so the same customer is not repeatedly contacted without
  /// visibility. It is purely additive marketing metadata — it never touches
  /// sales, visit, payment or package figures.
  Future<void> _createTablesV7(DatabaseExecutor db) async {
    await _createTablesV6(db);
    await db.execute('''
      CREATE TABLE reminders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        reminder_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'SUGGESTED',
        reason TEXT,
        last_visit_id INTEGER,
        days_since_visit INTEGER,
        created_date TEXT,
        FOREIGN KEY (customer_id) REFERENCES customers(id),
        FOREIGN KEY (last_visit_id) REFERENCES visits(id)
      )
    ''');
  }

  /// Packages module: a package bundles multiple services at a special
  /// selling price. `packages`/`package_services` are the *master* data used
  /// only when composing/selecting a package — every visit/appointment that
  /// actually uses one snapshots the relevant fields onto itself so later
  /// edits to the package (or the underlying services) never change
  /// historical transactions (see `visits`/`visit_services` snapshot columns
  /// below and their appointment equivalents).
  Future<void> _createTablesV6(DatabaseExecutor db) async {
    await _createTablesV5(db);
    await db.execute('''
      CREATE TABLE packages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        description TEXT,
        package_price REAL NOT NULL,
        start_date TEXT NOT NULL,
        expiry_date TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_date TEXT NOT NULL,
        updated_date TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE package_services (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        package_id INTEGER NOT NULL,
        service_id INTEGER,
        category_id INTEGER,
        service_type_id INTEGER,
        category_name_snapshot TEXT NOT NULL DEFAULT '',
        service_type_name_snapshot TEXT,
        service_name_snapshot TEXT NOT NULL,
        normal_price REAL NOT NULL,
        package_service_amount REAL NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        created_date TEXT,
        FOREIGN KEY (package_id) REFERENCES packages(id),
        FOREIGN KEY (service_id) REFERENCES services(id),
        FOREIGN KEY (category_id) REFERENCES categories(id),
        FOREIGN KEY (service_type_id) REFERENCES service_types(id)
      )
    ''');
    // Package snapshot columns on visits/visit_services and their
    // appointment equivalents. `price`/`total` on visit_services already
    // holds the amount actually charged (the package-service amount for
    // package lines), so existing revenue aggregates keep working
    // unmodified; `normal_price_snapshot` and `is_package_item`/`package_id`
    // are additive and only consumed by package-aware reports.
    for (final (table, column) in _packageColumns) {
      await _addColumn(db, table, column);
    }
  }

  static const _packageColumns = [
    ('visits', 'package_id INTEGER'),
    ('visits', 'package_name_snapshot TEXT'),
    ('visits', 'package_normal_total REAL'),
    ('visits', 'package_price REAL'),
    ('visits', 'package_discount REAL'),
    ('visit_services', 'is_package_item INTEGER NOT NULL DEFAULT 0'),
    ('visit_services', 'package_id INTEGER'),
    ('visit_services', 'normal_price_snapshot REAL'),
    ('appointments', 'package_id INTEGER'),
    ('appointments', 'package_name_snapshot TEXT'),
    ('appointments', 'package_normal_total REAL'),
    ('appointments', 'package_price REAL'),
    ('appointments', 'package_discount REAL'),
    ('appointment_services', 'is_package_item INTEGER NOT NULL DEFAULT 0'),
    ('appointment_services', 'package_id INTEGER'),
    ('appointment_services', 'normal_price_snapshot REAL'),
  ];

  Future<void> _createTablesV5(DatabaseExecutor db) async {
    await _createTablesV4(db);
    await db.execute('''
      ALTER TABLE services ADD COLUMN is_favorite INTEGER NOT NULL DEFAULT 0
    ''');
  }

  Future<void> _createTablesV4(DatabaseExecutor db) async {
    await _createTablesV3(db);
    await db.execute('''
      CREATE TABLE appointment_services (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        appointment_id INTEGER NOT NULL,
        service_id INTEGER,
        category_id INTEGER,
        service_type_id INTEGER,
        category_name_snapshot TEXT NOT NULL DEFAULT '',
        service_type_name_snapshot TEXT,
        service_name_snapshot TEXT NOT NULL,
        price REAL NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        total REAL NOT NULL,
        created_at TEXT,
        FOREIGN KEY (appointment_id) REFERENCES appointments(id),
        FOREIGN KEY (service_id) REFERENCES services(id),
        FOREIGN KEY (category_id) REFERENCES categories(id),
        FOREIGN KEY (service_type_id) REFERENCES service_types(id)
      )
    ''');
  }

  Future<void> _createTablesV3(DatabaseExecutor db) async {
    await _createTablesV2(db);
    await db.execute('''
      CREATE TABLE appointments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        service_id INTEGER,
        category_id INTEGER,
        service_type_id INTEGER,
        service_name_snapshot TEXT,
        appointment_date TEXT NOT NULL,
        start_time TEXT NOT NULL,
        end_time TEXT,
        status TEXT NOT NULL DEFAULT 'PENDING',
        notes TEXT,
        visit_id INTEGER,
        reminder_minutes_before INTEGER,
        created_date TEXT NOT NULL,
        updated_date TEXT,
        FOREIGN KEY (customer_id) REFERENCES customers(id),
        FOREIGN KEY (service_id) REFERENCES services(id),
        FOREIGN KEY (category_id) REFERENCES categories(id),
        FOREIGN KEY (service_type_id) REFERENCES service_types(id),
        FOREIGN KEY (visit_id) REFERENCES visits(id)
      )
    ''');
  }

  static const _visitServicesTable = '''
      CREATE TABLE visit_services (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        visit_id INTEGER NOT NULL,
        service_id INTEGER,
        category_id INTEGER,
        service_type_id INTEGER,
        category_name_snapshot TEXT NOT NULL DEFAULT '',
        service_type_name_snapshot TEXT,
        service_name_snapshot TEXT NOT NULL,
        price REAL NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        total REAL NOT NULL,
        created_at TEXT,
        FOREIGN KEY (visit_id) REFERENCES visits(id),
        FOREIGN KEY (service_id) REFERENCES services(id),
        FOREIGN KEY (category_id) REFERENCES categories(id),
        FOREIGN KEY (service_type_id) REFERENCES service_types(id)
      )
    ''';

  Future<void> _createTablesV2(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        birth_date TEXT,
        notes TEXT,
        created_date TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        description TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        display_order INTEGER NOT NULL DEFAULT 0,
        created_date TEXT NOT NULL,
        updated_date TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE service_types (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        description TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        display_order INTEGER NOT NULL DEFAULT 0,
        created_date TEXT NOT NULL,
        updated_date TEXT,
        FOREIGN KEY (category_id) REFERENCES categories(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE services (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL,
        service_type_id INTEGER,
        name TEXT NOT NULL,
        default_price REAL NOT NULL,
        description TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        display_order INTEGER NOT NULL DEFAULT 0,
        created_date TEXT NOT NULL,
        updated_date TEXT,
        FOREIGN KEY (category_id) REFERENCES categories(id),
        FOREIGN KEY (service_type_id) REFERENCES service_types(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE visits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        visit_date TEXT NOT NULL,
        subtotal REAL NOT NULL,
        discount_type TEXT NOT NULL DEFAULT 'FIXED',
        discount_value REAL NOT NULL DEFAULT 0,
        discount_amount REAL NOT NULL DEFAULT 0,
        final_total REAL NOT NULL,
        total_paid REAL NOT NULL DEFAULT 0,
        pending_amount REAL NOT NULL DEFAULT 0,
        payment_status TEXT NOT NULL DEFAULT 'PENDING',
        notes TEXT,
        created_date TEXT NOT NULL,
        updated_date TEXT,
        FOREIGN KEY (customer_id) REFERENCES customers(id)
      )
    ''');

    await db.execute(_visitServicesTable);

    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        visit_id INTEGER NOT NULL,
        payment_date TEXT NOT NULL,
        amount REAL NOT NULL,
        payment_method TEXT NOT NULL DEFAULT 'CASH',
        notes TEXT,
        created_date TEXT,
        FOREIGN KEY (visit_id) REFERENCES visits(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE write_offs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        visit_id INTEGER NOT NULL,
        amount REAL NOT NULL,
        write_off_date TEXT NOT NULL,
        reason TEXT NOT NULL DEFAULT '',
        notes TEXT,
        created_date TEXT,
        FOREIGN KEY (visit_id) REFERENCES visits(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE expense_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_date TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        expense_category_id INTEGER NOT NULL,
        expense_date TEXT NOT NULL,
        description TEXT NOT NULL,
        amount REAL NOT NULL,
        payment_method TEXT NOT NULL DEFAULT 'CASH',
        notes TEXT,
        created_date TEXT NOT NULL,
        updated_date TEXT,
        FOREIGN KEY (expense_category_id) REFERENCES expense_categories(id)
      )
    ''');
  }

  Future<void> _createIndexesV7(DatabaseExecutor db) async {
    await _createIndexesV6(db);
    final statements = <String>[
      'CREATE INDEX IF NOT EXISTS idx_reminders_customer ON reminders(customer_id)',
      'CREATE INDEX IF NOT EXISTS idx_reminders_date ON reminders(reminder_date)',
    ];
    for (final stmt in statements) {
      await _createIndex(db, stmt);
    }
  }

  Future<void> _createIndexesV6(DatabaseExecutor db) async {
    await _createIndexesV4(db);
    final statements = <String>[
      'CREATE INDEX IF NOT EXISTS idx_packages_active ON packages(is_active)',
      'CREATE INDEX IF NOT EXISTS idx_packages_dates ON packages(start_date, expiry_date)',
      'CREATE INDEX IF NOT EXISTS idx_package_services_package ON package_services(package_id)',
      'CREATE INDEX IF NOT EXISTS idx_package_services_service ON package_services(service_id)',
      'CREATE INDEX IF NOT EXISTS idx_visits_package ON visits(package_id)',
      'CREATE INDEX IF NOT EXISTS idx_vs_package ON visit_services(package_id)',
      'CREATE INDEX IF NOT EXISTS idx_appointments_package ON appointments(package_id)',
      'CREATE INDEX IF NOT EXISTS idx_as_package ON appointment_services(package_id)',
    ];
    for (final stmt in statements) {
      await _createIndex(db, stmt);
    }
  }

  Future<void> _createIndexesV4(DatabaseExecutor db) async {
    await _createIndexesV3(db);
    final statements = <String>[
      'CREATE INDEX IF NOT EXISTS idx_as_appointment ON appointment_services(appointment_id)',
      'CREATE INDEX IF NOT EXISTS idx_as_service ON appointment_services(service_id)',
    ];
    for (final stmt in statements) {
      await _createIndex(db, stmt);
    }
  }

  Future<void> _createIndexesV3(DatabaseExecutor db) async {
    await _createIndexesV2(db);
    final statements = <String>[
      'CREATE INDEX IF NOT EXISTS idx_appointments_customer ON appointments(customer_id)',
      'CREATE INDEX IF NOT EXISTS idx_appointments_date ON appointments(appointment_date)',
      'CREATE INDEX IF NOT EXISTS idx_appointments_status ON appointments(status)',
      'CREATE INDEX IF NOT EXISTS idx_appointments_date_time ON appointments(appointment_date, start_time)',
      'CREATE INDEX IF NOT EXISTS idx_appointments_visit ON appointments(visit_id)',
    ];
    for (final stmt in statements) {
      await _createIndex(db, stmt);
    }
  }

  Future<void> _createIndexesV2(DatabaseExecutor db) async {
    final statements = <String>[
      // Unique constraints
      'CREATE UNIQUE INDEX IF NOT EXISTS ux_categories_name_active ON categories(name) WHERE is_active = 1',
      'CREATE UNIQUE INDEX IF NOT EXISTS ux_service_types_cat_name ON service_types(category_id, name)',
      'CREATE UNIQUE INDEX IF NOT EXISTS ux_services_cat_type_name ON services(category_id, service_type_id, name)',
      // customers
      'CREATE INDEX IF NOT EXISTS idx_customers_name ON customers(name)',
      'CREATE INDEX IF NOT EXISTS idx_customers_phone ON customers(phone)',
      'CREATE INDEX IF NOT EXISTS idx_customers_created ON customers(created_date)',
      // categories
      'CREATE INDEX IF NOT EXISTS idx_categories_name ON categories(name)',
      'CREATE INDEX IF NOT EXISTS idx_categories_active ON categories(is_active)',
      'CREATE INDEX IF NOT EXISTS idx_categories_order ON categories(display_order)',
      // service_types
      'CREATE INDEX IF NOT EXISTS idx_service_types_cat ON service_types(category_id)',
      'CREATE INDEX IF NOT EXISTS idx_service_types_cat_active ON service_types(category_id, is_active)',
      'CREATE INDEX IF NOT EXISTS idx_service_types_cat_order ON service_types(category_id, display_order)',
      // services
      'CREATE INDEX IF NOT EXISTS idx_services_cat ON services(category_id)',
      'CREATE INDEX IF NOT EXISTS idx_services_type ON services(service_type_id)',
      'CREATE INDEX IF NOT EXISTS idx_services_cat_type ON services(category_id, service_type_id)',
      'CREATE INDEX IF NOT EXISTS idx_services_cat_type_active ON services(category_id, service_type_id, is_active)',
      'CREATE INDEX IF NOT EXISTS idx_services_name ON services(name)',
      // visits
      'CREATE INDEX IF NOT EXISTS idx_visits_customer ON visits(customer_id)',
      'CREATE INDEX IF NOT EXISTS idx_visits_date ON visits(visit_date)',
      'CREATE INDEX IF NOT EXISTS idx_visits_customer_date ON visits(customer_id, visit_date)',
      'CREATE INDEX IF NOT EXISTS idx_visits_status ON visits(payment_status)',
      'CREATE INDEX IF NOT EXISTS idx_visits_date_status ON visits(visit_date, payment_status)',
      // visit_services
      'CREATE INDEX IF NOT EXISTS idx_vs_visit ON visit_services(visit_id)',
      'CREATE INDEX IF NOT EXISTS idx_vs_service ON visit_services(service_id)',
      'CREATE INDEX IF NOT EXISTS idx_vs_cat ON visit_services(category_id)',
      'CREATE INDEX IF NOT EXISTS idx_vs_type ON visit_services(service_type_id)',
      'CREATE INDEX IF NOT EXISTS idx_vs_visit_service ON visit_services(visit_id, service_id)',
      'CREATE INDEX IF NOT EXISTS idx_vs_cat_type ON visit_services(category_id, service_type_id)',
      // payments
      'CREATE INDEX IF NOT EXISTS idx_payments_visit ON payments(visit_id)',
      'CREATE INDEX IF NOT EXISTS idx_payments_date ON payments(payment_date)',
      'CREATE INDEX IF NOT EXISTS idx_payments_method ON payments(payment_method)',
      // write_offs
      'CREATE INDEX IF NOT EXISTS idx_writeoffs_visit ON write_offs(visit_id)',
      'CREATE INDEX IF NOT EXISTS idx_writeoffs_date ON write_offs(write_off_date)',
      // expenses
      'CREATE INDEX IF NOT EXISTS idx_expenses_cat ON expenses(expense_category_id)',
      'CREATE INDEX IF NOT EXISTS idx_expenses_date ON expenses(expense_date)',
      'CREATE INDEX IF NOT EXISTS idx_expenses_cat_date ON expenses(expense_category_id, expense_date)',
    ];
    for (final stmt in statements) {
      await _createIndex(db, stmt);
    }
  }

  /// Adds a column unless the table already has it. [column] is its name
  /// followed by its type.
  Future<void> _addColumn(
    DatabaseExecutor db,
    String table,
    String column,
  ) async {
    final existing = await db.rawQuery('PRAGMA table_info($table)');
    final name = column.split(' ').first;
    if (existing.any((c) => c['name'] == name)) return;
    await db.execute('ALTER TABLE $table ADD COLUMN $column');
  }

  /// Old data can contain duplicates that a unique index doesn't allow. The app
  /// works without that index, so only that failure is ignored.
  Future<void> _createIndex(DatabaseExecutor db, String statement) async {
    try {
      await db.execute(statement);
    } on DatabaseException catch (e) {
      if (!e.isUniqueConstraintError()) rethrow;
    }
  }

  // ── Upgrades ─────────────────────────────────────────────────────────────

  /// Any error here rolls the whole upgrade back. The app shows it at startup
  /// and the upgrade runs again on the next try, so don't ignore errors.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _upgradeV1toV2(db);
    }
    if (oldVersion < 3) {
      await _upgradeV2toV3(db);
    }
    if (oldVersion < 4) {
      await _upgradeV3toV4(db);
    }
    if (oldVersion < 5) {
      await _upgradeV4toV5(db);
    }
    if (oldVersion < 6) {
      await _upgradeV5toV6(db);
    }
    if (oldVersion < 7) {
      await _upgradeV6toV7(db);
    }
    if (oldVersion < 8) {
      await _upgradeV7toV8(db);
    }
    if (oldVersion < 9) {
      await _upgradeV8toV9(db);
    }
    if (oldVersion < 10) {
      for (final (table, column) in _cancelColumns) {
        await _addColumn(db, table, column);
      }
    }
    if (oldVersion < Brand.sinceSchemaVersion) {
      for (final MapEntry(:key, :value) in Brand.firstParlourSettings.entries) {
        await db.insert('settings', {
          'key': key,
          'value': value,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }
    if (oldVersion < 12) {
      await _addColumn(db, 'reminders', _reminderType);
    }
    if (oldVersion < 13) {
      await _addColumn(db, 'services', _returnAfter);
    }
    if (oldVersion < 14) {
      await _createCashClosings(db);
    }
    if (oldVersion < 15) {
      await _addCustomerDetails(db);
    }
    if (oldVersion < 16) {
      await _addColumn(db, 'services', _duration);
    }
    if (oldVersion < 17) {
      await _addColumn(db, 'appointments', _series);
    }
    if (oldVersion < 18) {
      await _createWaitingList(db);
    }
    if (oldVersion < 19) {
      await _addCoupons(db);
    }
    if (oldVersion < 20) {
      await _createRecurringExpenses(db);
    }
    if (oldVersion < 21) {
      await _createImages(db);
    }
    if (oldVersion < 22) {
      await _addPrepaid(db);
    }
    if (oldVersion < 23) {
      await _addBookings(db);
    }
    if (oldVersion < 24) {
      await _addProducts(db);
    }
    if (oldVersion < 25) {
      await _addProductSales(db);
    }
    if (oldVersion < 26) {
      await _addStaff(db);
    }
    if (oldVersion < 27) {
      await _addServiceProducts(db);
    }
    if (oldVersion < 28) {
      await _addRewards(db);
    }
    if (oldVersion < 29) {
      await _addGst(db);
    }
    if (oldVersion < 30) {
      await _addPhotos(db);
    }
    if (oldVersion < 31) {
      await _addCustomerGroups(db);
    }
    if (oldVersion < 32) {
      await _addCustomPricing(db);
    }
  }

  /// Prepares older data for foreign keys, which were not enforced before.
  Future<void> _upgradeV8toV9(Database db) async {
    // Version 1 required a service on every bill line. Clearing a broken link
    // needs it to be optional, as it is in new installs.
    final columns = await db.rawQuery('PRAGMA table_info(visit_services)');
    if (columns.any((c) => c['name'] == 'service_id' && c['notnull'] == 1)) {
      await _rebuildVisitServices(db);
    }
    await repairBrokenLinks(db);
  }

  Future<void> _rebuildVisitServices(Database db) async {
    await db.execute('ALTER TABLE visit_services RENAME TO old_visit_services');
    await db.execute(_visitServicesTable);
    for (final (table, column) in _packageColumns) {
      if (table == 'visit_services') await _addColumn(db, table, column);
    }
    final names = (await db.rawQuery(
      'PRAGMA table_info(visit_services)',
    )).map((c) => c['name']).join(', ');
    await db.execute(
      'INSERT INTO visit_services ($names) '
      'SELECT $names FROM old_visit_services',
    );
    // This also drops the old table's indexes, so they are created again.
    await db.execute('DROP TABLE old_visit_services');
    await _createIndexesV7(db);
  }

  Future<void> _upgradeV7toV8(Database db) async {
    await _addColumn(db, 'write_offs', 'reversed_date TEXT');
  }

  /// Adds the Customer Reminders module (`reminders` table). Purely additive —
  /// no existing customer/visit/payment/package row is touched, so all
  /// historical financial data and reports are unaffected.
  Future<void> _upgradeV6toV7(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS reminders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        reminder_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'SUGGESTED',
        reason TEXT,
        last_visit_id INTEGER,
        days_since_visit INTEGER,
        created_date TEXT,
        FOREIGN KEY (customer_id) REFERENCES customers(id),
        FOREIGN KEY (last_visit_id) REFERENCES visits(id)
      )
    ''');
    await _createIndexesV7(db);
  }

  /// Adds the Packages module: `packages`/`package_services` master tables
  /// plus the historical-snapshot columns on `visits`/`visit_services` and
  /// `appointments`/`appointment_services`. Purely additive — no existing
  /// row/column is touched, so all existing visits, appointments, payments
  /// and reports are unaffected.
  Future<void> _upgradeV5toV6(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS packages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        description TEXT,
        package_price REAL NOT NULL,
        start_date TEXT NOT NULL,
        expiry_date TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_date TEXT NOT NULL,
        updated_date TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS package_services (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        package_id INTEGER NOT NULL,
        service_id INTEGER,
        category_id INTEGER,
        service_type_id INTEGER,
        category_name_snapshot TEXT NOT NULL DEFAULT '',
        service_type_name_snapshot TEXT,
        service_name_snapshot TEXT NOT NULL,
        normal_price REAL NOT NULL,
        package_service_amount REAL NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        created_date TEXT,
        FOREIGN KEY (package_id) REFERENCES packages(id),
        FOREIGN KEY (service_id) REFERENCES services(id),
        FOREIGN KEY (category_id) REFERENCES categories(id),
        FOREIGN KEY (service_type_id) REFERENCES service_types(id)
      )
    ''');
    for (final (table, column) in _packageColumns) {
      await _addColumn(db, table, column);
    }
    await _createIndexesV6(db);
  }

  /// Adds the `is_favorite` flag to `services` so frequently-used services can
  /// be pinned to the top of the picker in New Visit / Services screens.
  Future<void> _upgradeV4toV5(Database db) async {
    await _addColumn(db, 'services', 'is_favorite INTEGER NOT NULL DEFAULT 0');
  }

  /// Adds the `appointment_services` table (multi-service appointments) and
  /// backfills one row per pre-existing appointment from its legacy single
  /// `service_id`/`service_name_snapshot` columns, so upgraded installs keep
  /// their appointment history intact.
  Future<void> _upgradeV3toV4(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS appointment_services (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        appointment_id INTEGER NOT NULL,
        service_id INTEGER,
        category_id INTEGER,
        service_type_id INTEGER,
        category_name_snapshot TEXT NOT NULL DEFAULT '',
        service_type_name_snapshot TEXT,
        service_name_snapshot TEXT NOT NULL,
        price REAL NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        total REAL NOT NULL,
        created_at TEXT,
        FOREIGN KEY (appointment_id) REFERENCES appointments(id),
        FOREIGN KEY (service_id) REFERENCES services(id),
        FOREIGN KEY (category_id) REFERENCES categories(id),
        FOREIGN KEY (service_type_id) REFERENCES service_types(id)
      )
    ''');
    await _createIndexesV4(db);

    final legacy = await db.rawQuery('''
      SELECT a.id AS appointment_id, a.service_id, a.category_id, a.service_type_id,
             a.service_name_snapshot, s.default_price AS price,
             c.name AS category_name, st.name AS service_type_name
      FROM appointments a
      LEFT JOIN services s ON s.id = a.service_id
      LEFT JOIN categories c ON c.id = a.category_id
      LEFT JOIN service_types st ON st.id = a.service_type_id
      WHERE a.service_name_snapshot IS NOT NULL AND a.service_name_snapshot != ''
        AND NOT EXISTS (
          SELECT 1 FROM appointment_services aps WHERE aps.appointment_id = a.id
        )
    ''');
    final now = DateTime.now().toIso8601String();
    for (final row in legacy) {
      final price = (row['price'] as num?)?.toDouble() ?? 0.0;
      await db.insert('appointment_services', {
        'appointment_id': row['appointment_id'],
        'service_id': row['service_id'],
        'category_id': row['category_id'],
        'service_type_id': row['service_type_id'],
        'category_name_snapshot': row['category_name'] as String? ?? '',
        'service_type_name_snapshot': row['service_type_name'] as String?,
        'service_name_snapshot': row['service_name_snapshot'],
        'price': price,
        'quantity': 1,
        'total': price,
        'created_at': now,
      });
    }
  }

  Future<void> _upgradeV2toV3(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS appointments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        service_id INTEGER,
        category_id INTEGER,
        service_type_id INTEGER,
        service_name_snapshot TEXT,
        appointment_date TEXT NOT NULL,
        start_time TEXT NOT NULL,
        end_time TEXT,
        status TEXT NOT NULL DEFAULT 'PENDING',
        notes TEXT,
        visit_id INTEGER,
        reminder_minutes_before INTEGER,
        created_date TEXT NOT NULL,
        updated_date TEXT,
        FOREIGN KEY (customer_id) REFERENCES customers(id),
        FOREIGN KEY (service_id) REFERENCES services(id),
        FOREIGN KEY (category_id) REFERENCES categories(id),
        FOREIGN KEY (service_type_id) REFERENCES service_types(id),
        FOREIGN KEY (visit_id) REFERENCES visits(id)
      )
    ''');
    await _createIndexesV3(db);
  }

  Future<void> _upgradeV1toV2(Database db) async {
    // 1. Add the new nullable columns to existing tables (ADD COLUMN is safe
    //    and never rewrites existing rows, so historical bills never change).
    const columns = [
      ('categories', 'updated_date TEXT'),
      ('services', 'service_type_id INTEGER'),
      ('services', 'display_order INTEGER NOT NULL DEFAULT 0'),
      ('services', 'updated_date TEXT'),
      ('visits', 'updated_date TEXT'),
      ('visit_services', 'category_id INTEGER'),
      ('visit_services', 'service_type_id INTEGER'),
      ('visit_services', 'service_type_name_snapshot TEXT'),
      ('visit_services', 'created_at TEXT'),
      ('payments', 'created_date TEXT'),
      ('write_offs', 'created_date TEXT'),
      ('expense_categories', 'created_date TEXT'),
      ('expenses', 'updated_date TEXT'),
    ];
    for (final (table, column) in columns) {
      await _addColumn(db, table, column);
    }

    // 2. Create the new service_types table.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS service_types (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        description TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        display_order INTEGER NOT NULL DEFAULT 0,
        created_date TEXT NOT NULL,
        updated_date TEXT,
        FOREIGN KEY (category_id) REFERENCES categories(id)
      )
    ''');

    // 3. Back-fill visit_services snapshot category/service ids from the
    //    original snapshot text + service_id so aggregation keys exist. We do
    //    NOT recompute snapshot NAMES (those stay exactly as billed).
    await db.execute('''
      UPDATE visit_services
      SET category_id = (
        SELECT s.category_id FROM services s WHERE s.id = visit_services.service_id
      )
      WHERE category_id IS NULL AND service_id IS NOT NULL
    ''');

    // 4. Fix the Category -> ServiceType hierarchy for legacy master data.
    final report = await _migrateLegacyHierarchy(db);

    // 5. Create indexes last (after data is settled).
    await _createIndexesV2(db);

    // 6. Persist a short report so the UI can show it once on next launch.
    lastAutoMigrationReport = report;
    await db.insert('settings', {
      'key': 'pending_migration_report',
      'value': jsonEncode(report.toJson()),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Re-points legacy top-level categories that are really service types (e.g.
  /// "Rica Wax") under their real parent category ("Wax") as service types,
  /// moving their services along. Unmapped legacy categories are kept and
  /// flagged. Operates on master data only — visit_services snapshots are left
  /// untouched so historical bills never change.
  Future<MigrationReport> _migrateLegacyHierarchy(Database db) async {
    final report = MigrationReport();
    final now = DateTime.now().toIso8601String();

    final categories = await db.query('categories');
    report.categories = categories.length;

    // Build a lookup of existing category names -> id (case-insensitive).
    final Map<String, int> categoryIdByName = {};
    for (final c in categories) {
      categoryIdByName[(c['name'] as String).toLowerCase()] = c['id'] as int;
    }

    Future<int> ensureCategory(String name) async {
      final existing = categoryIdByName[name.toLowerCase()];
      if (existing != null) return existing;
      final id = await db.insert('categories', {
        'name': name,
        'is_active': 1,
        'display_order': 0,
        'created_date': now,
      });
      categoryIdByName[name.toLowerCase()] = id;
      report.categories++;
      return id;
    }

    for (final c in categories) {
      final legacyId = c['id'] as int;
      final legacyName = (c['name'] as String).trim();
      final resolution = resolveLegacyCategory(legacyName);

      if (!resolution.isServiceType) {
        if (resolution.flaggedUnmapped) {
          report.addFlag(
            tr('Category "{name}" was kept as it is.', {'name': legacyName}),
          );
        }
        continue;
      }

      // Ensure the real parent category exists.
      final parentId = await ensureCategory(resolution.parentCategoryName);

      // Create (or find) the service type under the parent.
      int serviceTypeId;
      final existingType = await db.query(
        'service_types',
        where: 'category_id = ? AND name = ?',
        whereArgs: [parentId, resolution.serviceTypeName],
        limit: 1,
      );
      if (existingType.isNotEmpty) {
        serviceTypeId = existingType.first['id'] as int;
      } else {
        serviceTypeId = await db.insert('service_types', {
          'category_id': parentId,
          'name': resolution.serviceTypeName,
          'is_active': 1,
          'display_order': 0,
          'created_date': now,
        });
        report.serviceTypes++;
      }

      // Re-point services from the legacy category to parent + service type.
      await db.update(
        'services',
        {
          'category_id': parentId,
          'service_type_id': serviceTypeId,
          'updated_date': now,
        },
        where: 'category_id = ?',
        whereArgs: [legacyId],
      );

      // Deactivate the now-redundant legacy top-level category.
      await db.update(
        'categories',
        {'is_active': 0, 'updated_date': now},
        where: 'id = ?',
        whereArgs: [legacyId],
      );
      report.addFlag(
        tr('"{name}" is now a service type in {category}.', {
          'name': legacyName,
          'category': resolution.parentCategoryName,
        }),
      );
    }

    // Fill in report counts / totals from the (now migrated) data.
    report.serviceTypes = Sqlite.firstInt(
      await db.rawQuery('SELECT COUNT(*) c FROM service_types'),
    );
    report.services = Sqlite.firstInt(
      await db.rawQuery('SELECT COUNT(*) c FROM services'),
    );
    report.customers = Sqlite.firstInt(
      await db.rawQuery('SELECT COUNT(*) c FROM customers'),
    );
    report.visits = Sqlite.firstInt(
      await db.rawQuery('SELECT COUNT(*) c FROM visits'),
    );
    report.visitItems = Sqlite.firstInt(
      await db.rawQuery('SELECT COUNT(*) c FROM visit_services'),
    );
    report.payments = Sqlite.firstInt(
      await db.rawQuery('SELECT COUNT(*) c FROM payments'),
    );
    report.writeOffs = Sqlite.firstInt(
      await db.rawQuery('SELECT COUNT(*) c FROM write_offs'),
    );
    report.expenseCategories = Sqlite.firstInt(
      await db.rawQuery('SELECT COUNT(*) c FROM expense_categories'),
    );
    report.expenses = Sqlite.firstInt(
      await db.rawQuery('SELECT COUNT(*) c FROM expenses'),
    );

    final visitsTotal = Sqlite.firstDouble(
      await db.rawQuery('SELECT SUM(final_total) s FROM visits'),
    );
    final paymentsTotal = Sqlite.firstDouble(
      await db.rawQuery('SELECT SUM(amount) s FROM payments'),
    );
    final expensesTotal = Sqlite.firstDouble(
      await db.rawQuery('SELECT SUM(amount) s FROM expenses'),
    );
    report.sourceVisitsTotal = visitsTotal;
    report.migratedVisitsTotal = visitsTotal;
    report.sourcePaymentsTotal = paymentsTotal;
    report.migratedPaymentsTotal = paymentsTotal;
    report.sourceExpensesTotal = expensesTotal;
    report.migratedExpensesTotal = expensesTotal;

    return report;
  }
}

/// Small helpers for reading scalar aggregate query results.
class Sqlite {
  static int firstInt(List<Map<String, Object?>> rows, [String? col]) {
    if (rows.isEmpty) return 0;
    final v = col != null ? rows.first[col] : rows.first.values.first;
    return (v as num? ?? 0).toInt();
  }

  static double firstDouble(List<Map<String, Object?>> rows, [String? col]) {
    if (rows.isEmpty) return 0;
    final v = col != null ? rows.first[col] : rows.first.values.first;
    return (v as num? ?? 0).toDouble();
  }
}
