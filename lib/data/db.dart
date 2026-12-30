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
      printer_mac TEXT NOT NULL DEFAULT '',
      printer_name TEXT NOT NULL DEFAULT '',
      paper_mm INTEGER NOT NULL DEFAULT 80,
      owner_pin_hash TEXT NOT NULL DEFAULT '',
      owner_pin_salt TEXT NOT NULL DEFAULT '',
      owner_pin_len INTEGER NOT NULL DEFAULT 6,
      owner_pin_attempts INTEGER NOT NULL DEFAULT 0,
      owner_pin_locked_until TEXT,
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
    '''CREATE TABLE suppliers(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      name TEXT NOT NULL,
      phone TEXT NOT NULL DEFAULT '',
      note TEXT NOT NULL DEFAULT '',
      opening_balance INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL,
      deleted_at TEXT
    )''',
    '''CREATE TABLE purchases(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      supplier TEXT NOT NULL DEFAULT '',
      at TEXT NOT NULL,
      total INTEGER NOT NULL DEFAULT 0,
      paid INTEGER NOT NULL DEFAULT 0,
      method TEXT NOT NULL DEFAULT 'cash',
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      deleted_at TEXT
    )''',
    '''CREATE TABLE purchase_lines(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      purchase_id INTEGER NOT NULL,
      item_id INTEGER,
      name TEXT NOT NULL,
      qty REAL NOT NULL,
      unit_cost INTEGER NOT NULL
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
    '''CREATE TABLE approval_requests(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      kind TEXT NOT NULL,
      employee_id INTEGER,
      employee_name TEXT NOT NULL DEFAULT '',
      amount INTEGER NOT NULL DEFAULT 0,
      ref TEXT NOT NULL DEFAULT '',
      note TEXT NOT NULL DEFAULT '',
      status TEXT NOT NULL DEFAULT 'pending',
      decided_by TEXT NOT NULL DEFAULT '',
      decided_at TEXT,
      created_at TEXT NOT NULL
    )''',
    '''CREATE TABLE audit_log(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      actor TEXT NOT NULL DEFAULT '',
      action TEXT NOT NULL,
      entity TEXT NOT NULL,
      entity_id INTEGER,
      detail TEXT NOT NULL DEFAULT '',
      employee_id INTEGER,
      device_id TEXT NOT NULL DEFAULT '',
      before_json TEXT NOT NULL DEFAULT '',
      after_json TEXT NOT NULL DEFAULT '',
      at TEXT NOT NULL
    )''',
    '''CREATE TABLE roles(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      key TEXT NOT NULL,
      name TEXT NOT NULL,
      system INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL
    )''',
    '''CREATE TABLE role_permissions(
      role_id INTEGER NOT NULL,
      perm TEXT NOT NULL,
      PRIMARY KEY(role_id, perm)
    )''',
    '''CREATE TABLE devices(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL DEFAULT 1,
      uid TEXT NOT NULL,
      name TEXT NOT NULL DEFAULT '',
      employee_id INTEGER,
      approved_at TEXT,
      approved_by TEXT NOT NULL DEFAULT '',
      revoked_at TEXT,
      last_seen_at TEXT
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
      role_id INTEGER,
      pin_hash TEXT NOT NULL DEFAULT '',
      pin_salt TEXT NOT NULL DEFAULT '',
      pin_len INTEGER NOT NULL DEFAULT 4,
      failed_attempts INTEGER NOT NULL DEFAULT 0,
      locked_until TEXT,
      member_uid TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL
    )''',
    'CREATE INDEX idx_invoices_issued ON invoices(issued_at)',
    'CREATE INDEX idx_lines_invoice ON invoice_lines(invoice_id)',
    'CREATE INDEX idx_moves_item ON stock_moves(item_id)',
    '''CREATE TABLE outbox(
      op_id TEXT PRIMARY KEY,
      device_id TEXT NOT NULL,
      kind TEXT NOT NULL,
      tbl TEXT NOT NULL,
      row_id TEXT NOT NULL,
      payload TEXT NOT NULL,
      hlc INTEGER NOT NULL,
      created_at TEXT NOT NULL,
      pushed INTEGER NOT NULL DEFAULT 0,
      attempts INTEGER NOT NULL DEFAULT 0
    )''',
    '''CREATE TABLE sync_ops(
      op_id TEXT PRIMARY KEY,
      applied_at TEXT NOT NULL
    )''',
    '''CREATE TABLE sync_state(
      id INTEGER PRIMARY KEY CHECK (id = 1),
      device_id TEXT NOT NULL,
      device_series TEXT NOT NULL DEFAULT 'A',
      last_hlc INTEGER NOT NULL DEFAULT 0,
      last_op_id TEXT NOT NULL DEFAULT '',
      last_sync_at TEXT
    )''',
    // مسودات الفواتير: فاتورة لسه ما اتعملتش، محفوظة محليًا عشان ترجع لها بعدين.
    // مش بتتزامن ومش بتأثر على المخزون ولا على أرصدة العملاء لحد ما تتحول لفاتورة.
    '''CREATE TABLE invoice_drafts(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      customer_id INTEGER NOT NULL DEFAULT 0,
      customer_name TEXT NOT NULL DEFAULT 'عميل نقدي',
      payment_method TEXT NOT NULL DEFAULT 'cash',
      discount INTEGER NOT NULL DEFAULT 0,
      discount_type TEXT NOT NULL DEFAULT 'amount',
      discount_value REAL NOT NULL DEFAULT 0,
      lines_json TEXT NOT NULL DEFAULT '[]'
    )''',
    'CREATE INDEX idx_outbox_pushed ON outbox(pushed)',
    'CREATE INDEX idx_items_barcode ON items(barcode)',
    'CREATE INDEX idx_inv_customer ON invoices(customer_id)',
  ];

  /// أعمدة المزامنة على كل جدول قابل للمزامنة (idempotent — تقدر تتنادى أكتر من مرة).
  static Future<void> _ensureSyncColumns(Database db) async {
    try {
      await db.execute("ALTER TABLE sync_state ADD COLUMN last_op_id TEXT NOT NULL DEFAULT ''");
    } catch (_) {}
    try {
      // مؤشر السحب: أعلى hlc وصل من السحابة. منفصل عن ساعة الجهاز، لأن
      // الساعة المحلية بتتقدم بالتعديلات المحلية وبالتالي بتخطّي عمليات
      // الأجهزة التانية اللي ساعتها أبطأ.
      await db.execute('ALTER TABLE sync_state ADD COLUMN pulled_hlc INTEGER NOT NULL DEFAULT 0');
    } catch (_) {}
    for (final t in ['stores', 'customers', 'items', 'invoices', 'payments', 'expenses', 'shifts', 'employees', 'purchases', 'purchase_lines', 'suppliers', 'audit_log']) {
      for (final col in [
        "updated_at TEXT NOT NULL DEFAULT ''",
        "device_id TEXT NOT NULL DEFAULT ''",
        "rev INTEGER NOT NULL DEFAULT 1",
        'hlc INTEGER NOT NULL DEFAULT 0',
        'deleted_at TEXT',
      ]) {
        try {
          await db.execute('ALTER TABLE $t ADD COLUMN $col');
        } catch (_) {
          // العمود موجود
        }
      }
    }
  }

  /// عمود الهوية العالمية `uid`: هوية المزامنة بين الأجهزة.
  /// الـ`id` الرقمي يفضل محلي للربط بين الجداول — والـ`uid` هو اللي بيسافر.
  /// نسخة عامة للاختبار والترقية اليدوية.
  static Future<void> ensureUidColumns(Database db) => _ensureUidColumns(db);

  static Future<void> _ensureUidColumns(Database db) async {
    String prefix = 'L';
    try {
      final st = await db.query('sync_state', where: 'id = 1', limit: 1);
      final dev = st.isEmpty ? '' : (st.first['device_id'] as String? ?? '');
      if (dev.isNotEmpty) prefix = dev;
    } catch (_) {}
    for (final t in ['stores', 'customers', 'items', 'invoices', 'payments', 'expenses', 'shifts', 'employees', 'purchases', 'purchase_lines', 'suppliers', 'audit_log']) {
      try {
        await db.execute('ALTER TABLE $t ADD COLUMN uid TEXT');
      } catch (_) {
        // العمود موجود
      }
      // تعبئة الصفوف القديمة بهوية ثابتة مبنية على الجهاز (ما تتغيّرش بعد كده)
      try {
        await db.rawUpdate(
            "UPDATE $t SET uid = ? || '-' || '$t-' || id WHERE uid IS NULL OR uid = ''", [prefix]);
      } catch (_) {}
      try {
        await db.execute('CREATE UNIQUE INDEX IF NOT EXISTS idx_${t}_uid ON $t(uid)');
      } catch (_) {
        // لو فيه تكرار قديم، الفهرس بيتخطى لحد ما يتصلح
      }
    }
  }

  /// إصلاح مرة واحدة: فواتير من غير عميل مسجّل (رقم صفر أو فاضي) بترجع لصاحبها
  /// لو فيه عميل واحد بس بنفس الاسم المحفوظ على الفاتورة.
  static Future<void> relinkOrphanInvoices(Database db) async {
    try {
      await db.rawUpdate('''
        UPDATE invoices SET customer_id = (
          SELECT c.id FROM customers c WHERE c.name = invoices.customer_name LIMIT 1)
        WHERE (customer_id IS NULL OR customer_id = 0)
          AND customer_name <> 'عميل نقدي'
          AND (SELECT COUNT(*) FROM customers c2 WHERE c2.name = invoices.customer_name) = 1
      ''');
    } catch (_) {
      // لو الجداول مش جاهزة، مفيش حاجة نصلحها
    }
  }

  static Future<Database> open({String? path, DatabaseFactory? factory}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), 'wared.db');
    _db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 17,
        singleInstance: false,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          for (final s in _schema) {
            await db.execute(s);
          }
          await _ensureSyncColumns(db);
          await _ensureUidColumns(db);
          await _ensurePrinterColumns(db);
          await _ensureAutoSyncColumn(db);
          await _ensureCloudUidColumn(db);
          await _ensureDiscountColumns(db);
          await _ensureLineNoteColumn(db);
          await _ensureSuppliers(db);
          await ensureStaffFoundation(db);
          await ensureApprovalRequests(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 3) {
            for (final t in ['outbox', 'sync_ops', 'sync_state']) {
              final ddl = _schema.firstWhere((x) => x.contains('CREATE TABLE $t('));
              await db.execute(ddl);
            }
            await _ensureSyncColumns(db);
          }
          if (oldVersion < 4) {
            await _ensureUidColumns(db);
          }
          if (oldVersion < 5) {
            for (final t in ['purchases', 'purchase_lines']) {
              final ddl = _schema.firstWhere((x) => x.contains('CREATE TABLE $t('));
              await db.execute(ddl);
            }
            await _ensureSyncColumns(db);
            await _ensureUidColumns(db);
          }
          if (oldVersion < 16) {
            try {
              await db.execute(
                  "ALTER TABLE employees ADD COLUMN member_uid TEXT NOT NULL DEFAULT ''");
            } catch (_) {
              // العمود موجود
            }
          }
          if (oldVersion < 17) {
            await _ensureCloudUidColumn(db);
          }
          if (oldVersion < 6) {
            await _ensurePrinterColumns(db);
          }
          if (oldVersion < 9) {
            await _ensureDiscountColumns(db);
          }
          if (oldVersion < 8) {
            await _ensureAutoSyncColumn(db);
          await _ensureCloudUidColumn(db);
          }
          if (oldVersion < 7) {
            // فواتير الشراء بقت بتتزامن — فمحتاجة نفس أعمدة المزامنة والهوية.
            await _ensureSyncColumns(db);
            await _ensureUidColumns(db);
          }
          if (oldVersion < 12) {
            await _ensureLineNoteColumn(db);
          }
          if (oldVersion < 15) {
            // طلبات الموافقة: خصم فوق الحد وإرجاع فاتورة.
            await ensureApprovalRequests(db);
          }
          if (oldVersion < 14) {
            // أساس حسابات الموظفين: أدوار وصلاحيات، أجهزة معتمدة،
            // كود مبصوم لكل موظف، وتدقيق فيه الموظف والجهاز.
            await ensureStaffFoundation(db);
          }
          if (oldVersion < 13) {
            // الموردين بقوا جدول بحساب لكل مورد، والمشتريات القديمة بتتربط بالاسم.
            await _ensureSuppliers(db);
          }
          if (oldVersion < 11) {
            await db.execute(_schema
                .firstWhere((x) => x.contains('CREATE TABLE invoice_drafts(')));
          }
          if (oldVersion < 10) {
            // فواتير اتسجلت قبل إصلاح اختيار العميل كانت بتحمل رقم عميل صفر،
            // فرصيد العميل فضل صفر. بنربطها بالعميل اللي اسمه مطابق ووحيد.
            await relinkOrphanInvoices(db);
          }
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

  /// أساس حسابات الموظفين (إصدار ١٤): أدوار، صلاحيات، أجهزة، كود مبصوم،
  /// وأعمدة تدقيق. كل خطوة لوحدها عشان الترقية تكمل لو حاجة موجودة.
  static Future<void> ensureStaffFoundation(Database db) async {
    for (final t in ['roles', 'role_permissions', 'devices']) {
      try {
        final ddl = _schema.firstWhere((x) => x.contains('CREATE TABLE $t('));
        await db.execute(ddl);
      } catch (_) {
        // الجدول موجود
      }
    }
    for (final col in [
      'role_id INTEGER',
      "pin_hash TEXT NOT NULL DEFAULT ''",
      "pin_salt TEXT NOT NULL DEFAULT ''",
      'pin_len INTEGER NOT NULL DEFAULT 4',
      'failed_attempts INTEGER NOT NULL DEFAULT 0',
      'locked_until TEXT',
    ]) {
      try {
        await db.execute('ALTER TABLE employees ADD COLUMN $col');
      } catch (_) {
        // العمود موجود
      }
    }
    for (final col in [
      "owner_pin_hash TEXT NOT NULL DEFAULT ''",
      "owner_pin_salt TEXT NOT NULL DEFAULT ''",
      'owner_pin_len INTEGER NOT NULL DEFAULT 6',
      'owner_pin_attempts INTEGER NOT NULL DEFAULT 0',
      'owner_pin_locked_until TEXT',
    ]) {
      try {
        await db.execute('ALTER TABLE stores ADD COLUMN $col');
      } catch (_) {
        // العمود موجود
      }
    }
    for (final col in [
      'employee_id INTEGER',
      "device_id TEXT NOT NULL DEFAULT ''",
      "before_json TEXT NOT NULL DEFAULT ''",
      "after_json TEXT NOT NULL DEFAULT ''",
    ]) {
      try {
        await db.execute('ALTER TABLE audit_log ADD COLUMN $col');
      } catch (_) {
        // العمود موجود
      }
    }
  }

  /// جدول طلبات الموافقة (إصدار ١٥): خصم فوق الحد أو إرجاع فاتورة.
  /// الطلب بيتقفل لحد ما صاحب المحل أو المدير يوافق أو يرفض.
  static Future<void> ensureApprovalRequests(Database db) async {
    try {
      await db.execute(_schema
          .firstWhere((s) => s.contains('CREATE TABLE approval_requests(')));
    } catch (_) {
      // الجدول موجود
    }
    for (final c in [
      ('employee_id', 'INTEGER'),
      ('employee_name', "TEXT NOT NULL DEFAULT ''"),
      ('amount', 'INTEGER NOT NULL DEFAULT 0'),
      ('ref', "TEXT NOT NULL DEFAULT ''"),
      ('note', "TEXT NOT NULL DEFAULT ''"),
      ('status', "TEXT NOT NULL DEFAULT 'pending'"),
      ('decided_by', "TEXT NOT NULL DEFAULT ''"),
      ('decided_at', 'TEXT'),
    ]) {
      try {
        await db.execute('ALTER TABLE approval_requests ADD COLUMN ${c.$1} ${c.$2}');
      } catch (_) {
        // العمود موجود
      }
    }
  }

  /// جدول الموردين (إصدار ١٣): كل مورد له حساب، والمشتريات بتتربط بيه.
  static Future<void> _ensureSuppliers(Database db) async {
    try {
      await db.execute(_schema.firstWhere((s) => s.contains('CREATE TABLE suppliers(')));
    } catch (_) {
      // الجدول موجود
    }
    try {
      await db.execute('ALTER TABLE purchases ADD COLUMN supplier_id INTEGER');
    } catch (_) {
      // العمود موجود
    }
    for (final col in [
      "updated_at TEXT NOT NULL DEFAULT ''",
      "device_id TEXT NOT NULL DEFAULT ''",
      'rev INTEGER NOT NULL DEFAULT 1',
      'hlc INTEGER NOT NULL DEFAULT 0',
      'uid TEXT',
    ]) {
      try {
        await db.execute('ALTER TABLE suppliers ADD COLUMN $col');
      } catch (_) {
        // العمود موجود
      }
    }
    // المشتريات القديمة كان فيها اسم المورد نصًا: بنعمل مورد لكل اسم ونربطه.
    try {
      final rows = await db.rawQuery(
          "SELECT DISTINCT supplier FROM purchases WHERE supplier IS NOT NULL AND TRIM(supplier) <> ''");
      for (final r in rows) {
        final name = (r['supplier'] as String).trim();
        final found = await db.query('suppliers',
            columns: ['id'], where: 'name = ?', whereArgs: [name], limit: 1);
        final int id;
        if (found.isEmpty) {
          id = await db.insert('suppliers', {
            'name': name,
            'created_at': DateTime.now().toIso8601String(),
          });
        } else {
          id = found.first['id'] as int;
        }
        await db.rawUpdate(
            'UPDATE purchases SET supplier_id = ? WHERE supplier = ? AND supplier_id IS NULL',
            [id, r['supplier']]);
      }
      await db.rawUpdate(
          "UPDATE suppliers SET uid = 'L-suppliers-' || id WHERE uid IS NULL OR uid = ''");
    } catch (_) {
      // لو حاجة منهم مش موجودة، الترقية تكمل
    }
  }

  /// ملاحظة على سطر الفاتورة (إصدار ١٢).
  static Future<void> _ensureLineNoteColumn(Database db) async {
    try {
      await db.execute("ALTER TABLE invoice_lines ADD COLUMN note TEXT NOT NULL DEFAULT ''");
    } catch (_) {
      // العمود موجود بالفعل
    }
  }

  /// أعمدة الخصم على الفاتورة (إصدار ٩).
  static Future<void> _ensureDiscountColumns(Database db) async {
    for (final sql in [
      'ALTER TABLE invoices ADD COLUMN discount INTEGER NOT NULL DEFAULT 0',
      "ALTER TABLE invoices ADD COLUMN discount_type TEXT NOT NULL DEFAULT 'amount'",
      'ALTER TABLE invoices ADD COLUMN discount_value REAL NOT NULL DEFAULT 0',
    ]) {
      try {
        await db.execute(sql);
      } catch (_) {
        // العمود موجود بالفعل
      }
    }
  }

  /// عمود المزامنة التلقائية (إصدار ٨): مفعّلة افتراضيًا.
  static Future<void> _ensureAutoSyncColumn(Database db) async {
    try {
      await db.execute('ALTER TABLE stores ADD COLUMN auto_sync INTEGER NOT NULL DEFAULT 1');
    } catch (_) {
      // العمود موجود بالفعل
    }
  }

  /// عمود الحساب السحابي (إصدار ١٧): الجهاز بيخص حساب واحد، والعمود ده هو
  /// اللي بيمنع رفع بيانات محل على حساب محل تاني.
  static Future<void> _ensureCloudUidColumn(Database db) async {
    try {
      await db.execute("ALTER TABLE stores ADD COLUMN cloud_uid TEXT NOT NULL DEFAULT ''");
    } catch (_) {
      // العمود موجود بالفعل
    }
  }

  /// أعمدة الطابعة (إصدار ٦): الطابعة المحفوظة ومقاس الورق.
  static Future<void> _ensurePrinterColumns(Database db) async {
    for (final sql in [
      "ALTER TABLE stores ADD COLUMN printer_mac TEXT NOT NULL DEFAULT ''",
      "ALTER TABLE stores ADD COLUMN printer_name TEXT NOT NULL DEFAULT ''",
      "ALTER TABLE stores ADD COLUMN paper_mm INTEGER NOT NULL DEFAULT 80",
    ]) {
      try {
        await db.execute(sql);
      } catch (_) {
        // العمود موجود بالفعل
      }
    }
  }

  static Future<Database> instance() async => _db ??= await open();
}
