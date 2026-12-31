import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';

/// ترقية قاعدة قديمة حقيقية في مكانها (مش تثبيت جديد).
///
/// ده اللي حصل على تليفون المستخدم: القاعدة اتعملت على إصدار قديم، والخطوات
/// اللي بتضيف عمود زي `pulled_hlc` أو `uid` كانت مربوطة بنطاق إصدارات، فما
/// اتنفذتش عليه أبداً — وكل مزامنة وقعت عند UPDATE sync_state، وحفظ الفاتورة
/// وقع عند SELECT uid FROM audit_log.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('قاعدة قديمة (نسخة ٩): الترقية بتضيف pulled_hlc وuid قبل أي استعلام', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('wared-upgrade');
    final path = '${dir.path}/wared.db';

    // ١) قاعدة بالشكل القديم بالظبط: من غير pulled_hlc، ومن غير uid في audit_log،
    //    ومن غير cloud_uid في stores.
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 9,
        onCreate: (db, v) async {
          await db.execute('''CREATE TABLE stores(
            id INTEGER PRIMARY KEY, name TEXT NOT NULL DEFAULT '', phone TEXT NOT NULL DEFAULT '',
            address TEXT NOT NULL DEFAULT '', vat_number TEXT NOT NULL DEFAULT '',
            country TEXT NOT NULL DEFAULT 'eg', business_type TEXT NOT NULL DEFAULT '',
            logo_path TEXT, invoice_seq INTEGER NOT NULL DEFAULT 0,
            tax_inclusive INTEGER NOT NULL DEFAULT 1, theme_mode TEXT NOT NULL DEFAULT 'system',
            printer_mac TEXT NOT NULL DEFAULT '', printer_name TEXT NOT NULL DEFAULT '',
            paper_mm INTEGER NOT NULL DEFAULT 80, created_at TEXT NOT NULL)''');
          await db.execute('''CREATE TABLE audit_log(
            id INTEGER PRIMARY KEY AUTOINCREMENT, store_id INTEGER NOT NULL DEFAULT 1,
            actor TEXT NOT NULL DEFAULT '', action TEXT NOT NULL DEFAULT '',
            entity TEXT NOT NULL DEFAULT '', entity_id INTEGER, detail TEXT NOT NULL DEFAULT '',
            at TEXT NOT NULL)''');
          // sync_state بالشكل القديم: مفيش pulled_hlc
          await db.execute('''CREATE TABLE sync_state(
            id INTEGER PRIMARY KEY, device_id TEXT NOT NULL DEFAULT '',
            device_series TEXT NOT NULL DEFAULT '', last_hlc INTEGER NOT NULL DEFAULT 0,
            last_sync_at TEXT NOT NULL DEFAULT '')''');
          await db.execute('''CREATE TABLE customers(
            id INTEGER PRIMARY KEY AUTOINCREMENT, store_id INTEGER NOT NULL DEFAULT 1,
            name TEXT NOT NULL, phone TEXT NOT NULL DEFAULT '', note TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL, deleted_at TEXT)''');
          await db.execute('''CREATE TABLE items(
            id INTEGER PRIMARY KEY AUTOINCREMENT, store_id INTEGER NOT NULL DEFAULT 1,
            name TEXT NOT NULL, unit TEXT NOT NULL DEFAULT 'قطعة',
            sell_price INTEGER NOT NULL DEFAULT 0, buy_price INTEGER NOT NULL DEFAULT 0,
            stock REAL NOT NULL DEFAULT 0, low_stock REAL NOT NULL DEFAULT 0,
            barcode TEXT NOT NULL DEFAULT '', image_path TEXT,
            created_at TEXT NOT NULL, deleted_at TEXT)''');
          await db.execute('''CREATE TABLE invoices(
            id INTEGER PRIMARY KEY AUTOINCREMENT, store_id INTEGER NOT NULL DEFAULT 1,
            seq INTEGER NOT NULL, customer_id INTEGER, customer_name TEXT NOT NULL DEFAULT 'عميل نقدي',
            issued_at TEXT NOT NULL, subtotal INTEGER NOT NULL DEFAULT 0, tax INTEGER NOT NULL DEFAULT 0,
            total INTEGER NOT NULL DEFAULT 0, tax_rate REAL NOT NULL DEFAULT 0.14,
            tax_inclusive INTEGER NOT NULL DEFAULT 1, paid INTEGER NOT NULL DEFAULT 0,
            status TEXT NOT NULL DEFAULT 'paid', payment_method TEXT NOT NULL DEFAULT 'cash',
            note TEXT NOT NULL DEFAULT '', qr TEXT NOT NULL DEFAULT '', returned_at TEXT)''');
          await db.execute('''CREATE TABLE invoice_lines(
            id INTEGER PRIMARY KEY AUTOINCREMENT, invoice_id INTEGER NOT NULL,
            item_id INTEGER NOT NULL, name TEXT NOT NULL, qty REAL NOT NULL,
            unit_price INTEGER NOT NULL, line_total INTEGER NOT NULL)''');
          await db.execute('''CREATE TABLE stock_moves(
            id INTEGER PRIMARY KEY AUTOINCREMENT, store_id INTEGER NOT NULL DEFAULT 1,
            item_id INTEGER NOT NULL, delta REAL NOT NULL, reason TEXT NOT NULL,
            ref_id INTEGER, at TEXT NOT NULL, note TEXT NOT NULL DEFAULT '')''');
          await db.execute('''CREATE TABLE payments(
            id INTEGER PRIMARY KEY AUTOINCREMENT, store_id INTEGER NOT NULL DEFAULT 1,
            customer_id INTEGER NOT NULL, invoice_id INTEGER, amount INTEGER NOT NULL,
            method TEXT NOT NULL DEFAULT 'cash', paid_at TEXT NOT NULL,
            note TEXT NOT NULL DEFAULT '')''');
          await db.execute('''CREATE TABLE expenses(
            id INTEGER PRIMARY KEY AUTOINCREMENT, store_id INTEGER NOT NULL DEFAULT 1,
            category TEXT NOT NULL, amount INTEGER NOT NULL, paid_at TEXT NOT NULL,
            method TEXT NOT NULL DEFAULT 'cash', note TEXT NOT NULL DEFAULT '')''');
          await db.execute('''CREATE TABLE shifts(
            id INTEGER PRIMARY KEY AUTOINCREMENT, store_id INTEGER NOT NULL DEFAULT 1,
            opened_at TEXT NOT NULL, closed_at TEXT, opening_cash INTEGER NOT NULL DEFAULT 0,
            counted_cash INTEGER, expected_cash INTEGER NOT NULL DEFAULT 0,
            cashier TEXT NOT NULL DEFAULT '', note TEXT NOT NULL DEFAULT '')''');
          await db.execute('''CREATE TABLE suppliers(
            id INTEGER PRIMARY KEY AUTOINCREMENT, store_id INTEGER NOT NULL DEFAULT 1,
            name TEXT NOT NULL, phone TEXT NOT NULL DEFAULT '', note TEXT NOT NULL DEFAULT '',
            opening_balance INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL,
            deleted_at TEXT)''');
          await db.execute('''CREATE TABLE purchases(
            id INTEGER PRIMARY KEY AUTOINCREMENT, store_id INTEGER NOT NULL DEFAULT 1,
            supplier TEXT NOT NULL DEFAULT '', at TEXT NOT NULL, total INTEGER NOT NULL DEFAULT 0,
            paid INTEGER NOT NULL DEFAULT 0, method TEXT NOT NULL DEFAULT 'cash',
            note TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL, deleted_at TEXT)''');
          await db.execute('''CREATE TABLE purchase_lines(
            id INTEGER PRIMARY KEY AUTOINCREMENT, purchase_id INTEGER NOT NULL,
            item_id INTEGER, name TEXT NOT NULL, qty REAL NOT NULL,
            unit_cost INTEGER NOT NULL)''');
          await db.execute('''CREATE TABLE outbox(
            op_id TEXT PRIMARY KEY, device_id TEXT NOT NULL DEFAULT '',
            kind TEXT NOT NULL DEFAULT '', tbl TEXT NOT NULL DEFAULT '',
            row_id TEXT NOT NULL DEFAULT '', payload TEXT NOT NULL DEFAULT '',
            hlc INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL DEFAULT '',
            pushed INTEGER NOT NULL DEFAULT 0, attempts INTEGER NOT NULL DEFAULT 0)''');
          await db.execute('''CREATE TABLE sync_ops(
            op_id TEXT PRIMARY KEY, applied_at TEXT NOT NULL DEFAULT '')''');
        },
      ),
    );
    await old.insert('stores', {'created_at': '2026-01-01T00:00:00.000', 'name': 'بقالة النور'});
    await old.insert('audit_log', {'at': '2026-01-01T00:00:00.000', 'action': 'أصدر فاتورة'});
    await old.insert('sync_state', {'id': 1, 'device_id': 'dhp', 'device_series': 'A', 'last_hlc': 7});
    await old.close();

    // ٢) التطبيق الجديد بيفتح نفس الملف → onUpgrade لازم يكمّل الشكل الجديد.
    final db = await Db.open(path: path, factory: databaseFactoryFfi);

    Future<Set<String>> cols(String t) async {
      final rows = await db.rawQuery('PRAGMA table_info($t)');
      return rows.map((r) => r['name'] as String).toSet();
    }

    expect((await cols('sync_state')).contains('pulled_hlc'), isTrue,
        reason: 'من غير العمود ده كل مزامنة بتقع عند UPDATE sync_state');
    expect((await cols('sync_state')).contains('last_op_id'), isTrue);
    expect((await cols('audit_log')).contains('uid'), isTrue,
        reason: 'من غير العمود ده حفظ الفاتورة بيقع عند SELECT uid FROM audit_log');
    expect((await cols('stores')).contains('cloud_uid'), isTrue,
        reason: 'من غير العمود ده حارس المحل مالوش قيمة صحيحة يقارنها');
    expect((await cols('items')).contains('uid'), isTrue);

    // ٣) نفس الاستعلامين اللي وقعوا على تليفونه لازم يعدّوا دلوقتي.
    await db.rawUpdate(
      'UPDATE sync_state SET last_hlc = ?, pulled_hlc = ?, last_op_id = ?, last_sync_at = ?',
      [8, 0, 'dhp-6', '2026-12-31T03:42:15'],
    );
    final st = await db.query('sync_state', where: 'id = 1');
    expect(st.first['pulled_hlc'], 0);

    final audit = await db.query('audit_log', columns: ['uid'], where: 'id = ?', whereArgs: [1], limit: 1);
    expect(audit, hasLength(1));
    expect((audit.first['uid'] as String?)?.isNotEmpty, isTrue,
        reason: 'الصف القديم لازم ياخد هوية، مش يفضل فاضي');

    // ٤) صف المحل القديم بياخد cloud_uid فاضي (يعني «مش مربوط») مش قيمة غلط.
    final store = await db.query('stores', where: 'id = 1');
    expect(store.first['cloud_uid'], '');

    await db.close();
    await dir.delete(recursive: true);
  });

  test('الترقية من نسخة ١٦ (آخر نسخة قبل cloud_uid) بتضيف كل الأعمدة برضه', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('wared-upgrade16');
    final path = '${dir.path}/wared.db';
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 16,
        onCreate: (db, v) async {
          await db.execute('''CREATE TABLE stores(
            id INTEGER PRIMARY KEY, name TEXT NOT NULL DEFAULT '', phone TEXT NOT NULL DEFAULT '',
            address TEXT NOT NULL DEFAULT '', vat_number TEXT NOT NULL DEFAULT '',
            country TEXT NOT NULL DEFAULT 'eg', business_type TEXT NOT NULL DEFAULT '',
            logo_path TEXT, invoice_seq INTEGER NOT NULL DEFAULT 0,
            tax_inclusive INTEGER NOT NULL DEFAULT 1, theme_mode TEXT NOT NULL DEFAULT 'system',
            printer_mac TEXT NOT NULL DEFAULT '', printer_name TEXT NOT NULL DEFAULT '',
            paper_mm INTEGER NOT NULL DEFAULT 80, created_at TEXT NOT NULL)''');
          await db.execute('''CREATE TABLE sync_state(
            id INTEGER PRIMARY KEY, device_id TEXT NOT NULL DEFAULT '',
            device_series TEXT NOT NULL DEFAULT '', last_hlc INTEGER NOT NULL DEFAULT 0,
            last_sync_at TEXT NOT NULL DEFAULT '', last_op_id TEXT NOT NULL DEFAULT '')''');
        },
      ),
    );
    await old.insert('sync_state', {'id': 1, 'device_id': 'dhp'});
    await old.close();

    final db = await Db.open(path: path, factory: databaseFactoryFfi);
    final cols = (await db.rawQuery('PRAGMA table_info(sync_state)'))
        .map((r) => r['name'] as String)
        .toSet();
    expect(cols.contains('pulled_hlc'), isTrue);
    await db.rawUpdate('UPDATE sync_state SET pulled_hlc = ? WHERE id = 1', [0]);
    await db.close();
    await dir.delete(recursive: true);
  });
}
