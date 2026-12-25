import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// قاعدة البيانات المحلية — كل الجداول محلية على الجهاز، بلا شبكة.
class Db {
  static Database? _db;

  static const _schema = <String>[
    '''CREATE TABLE stores(
      id INTEGER PRIMARY KEY,
      name TEXT NOT NULL DEFAULT '',
      phone TEXT NOT NULL DEFAULT '',
      address TEXT NOT NULL DEFAULT '',
      vat_number TEXT NOT NULL DEFAULT '',
      country TEXT NOT NULL DEFAULT 'eg',
      business_type TEXT NOT NULL DEFAULT '',
      logo_path TEXT,
      invoice_seq INTEGER NOT NULL DEFAULT 0,
      tax_inclusive INTEGER NOT NULL DEFAULT 1,
      theme_mode TEXT NOT NULL DEFAULT 'system',
      store_code TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL
    )''',
    '''CREATE TABLE customers(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      name TEXT NOT NULL,
      phone TEXT NOT NULL DEFAULT '',
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      deleted_at TEXT
    )''',
    '''CREATE TABLE items(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      name TEXT NOT NULL,
      unit TEXT NOT NULL DEFAULT 'قطعة',
      sell_price INTEGER NOT NULL DEFAULT 0,
      buy_price INTEGER NOT NULL DEFAULT 0,
      stock REAL NOT NULL DEFAULT 0,
      low_stock REAL NOT NULL DEFAULT 0,
      barcode TEXT NOT NULL DEFAULT '',
      image_path TEXT,
      created_at TEXT NOT NULL,
      deleted_at TEXT
    )''',
    '''CREATE TABLE invoices(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      seq INTEGER NOT NULL,
      customer_id INTEGER,
      customer_name TEXT NOT NULL DEFAULT 'عميل نقدي',
      issued_at TEXT NOT NULL,
      subtotal INTEGER NOT NULL DEFAULT 0,
      tax INTEGER NOT NULL DEFAULT 0,
      total INTEGER NOT NULL DEFAULT 0,
      tax_rate REAL NOT NULL DEFAULT 0.14,
      tax_inclusive INTEGER NOT NULL DEFAULT 1,
      paid INTEGER NOT NULL DEFAULT 0,
      status TEXT NOT NULL DEFAULT 'paid',
      payment_method TEXT NOT NULL DEFAULT 'cash',
      note TEXT NOT NULL DEFAULT '',
      qr TEXT NOT NULL DEFAULT '',
      returned_at TEXT
    )''',
    '''CREATE TABLE invoice_lines(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      invoice_id INTEGER NOT NULL,
      item_id INTEGER NOT NULL,
      name TEXT NOT NULL,
      qty REAL NOT NULL,
      unit_price INTEGER NOT NULL,
      line_total INTEGER NOT NULL
    )''',
    '''CREATE TABLE payments(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      customer_id INTEGER NOT NULL,
      invoice_id INTEGER,
      amount INTEGER NOT NULL,
      method TEXT NOT NULL DEFAULT 'cash',
      paid_at TEXT NOT NULL,
      note TEXT NOT NULL DEFAULT ''
    )''',
    '''CREATE TABLE stock_moves(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      item_id INTEGER NOT NULL,
      delta REAL NOT NULL,
      reason TEXT NOT NULL,
      ref_id INTEGER,
      at TEXT NOT NULL,
      note TEXT NOT NULL DEFAULT ''
    )''',
    '''CREATE TABLE expenses(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      category TEXT NOT NULL,
      amount INTEGER NOT NULL,
      paid_at TEXT NOT NULL,
      method TEXT NOT NULL DEFAULT 'cash',
      note TEXT NOT NULL DEFAULT ''
    )''',
    '''CREATE TABLE shifts(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      opened_at TEXT NOT NULL,
      closed_at TEXT,
      opening_cash INTEGER NOT NULL DEFAULT 0,
      counted_cash INTEGER,
      expected_cash INTEGER NOT NULL DEFAULT 0,
      cashier TEXT NOT NULL DEFAULT '',
      note TEXT NOT NULL DEFAULT ''
    )''',
    '''CREATE TABLE audit_log(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      actor TEXT NOT NULL DEFAULT '',
      action TEXT NOT NULL,
      entity TEXT NOT NULL,
      entity_id INTEGER,
      detail TEXT NOT NULL DEFAULT '',
      at TEXT NOT NULL
    )''',
    '''CREATE TABLE employees(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      name TEXT NOT NULL,
      role TEXT NOT NULL DEFAULT 'cashier',
      active INTEGER NOT NULL DEFAULT 1,
      can_invoice INTEGER NOT NULL DEFAULT 1,
      can_return INTEGER NOT NULL DEFAULT 1,
      can_see_profit INTEGER NOT NULL DEFAULT 0,
      can_discount_over_10 INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL
    )''',
    'CREATE INDEX idx_invoices_issued ON invoices(issued_at)',
    'CREATE INDEX idx_lines_invoice ON invoice_lines(invoice_id)',
    'CREATE INDEX idx_moves_item ON stock_moves(item_id)',
    'CREATE INDEX idx_items_barcode ON items(barcode)',
    'CREATE INDEX idx_inv_customer ON invoices(customer_id)',
  ];

  static Future<Database> open({String? path, DatabaseFactory? factory}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), 'wared.db');
    _db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 2,
        singleInstance: false,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          for (final s in _schema) {
            await db.execute(s);
          }
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute(_schema.firstWhere((s) => s.contains('CREATE TABLE employees')));
            try {
              await db.execute("ALTER TABLE stores ADD COLUMN store_code TEXT NOT NULL DEFAULT ''");
            } catch (_) {
              // العمود موجود بالفعل
            }
          }
        },
      ),
    );
    return _db!;
  }

  static Future<Database> instance() async => _db ??= await open();
}
