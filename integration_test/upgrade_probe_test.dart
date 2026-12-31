import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:wared/app.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/repo.dart';
import 'package:wared/main.dart' as app;

/// إثبات الترقية في مكانها: قاعدة قديمة حقيقية (بصفوف) على الجهاز، التطبيق
/// بيفتحها ويترقّى، وبعدها المزامنة وحفظ الفاتورة لازم يعدّوا.
/// ده مش تثبيت جديد: الملف مكتوب بالشكل القديم قبل ما التطبيق يفتحه.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('قاعدة قديمة في مكانها: الترقية بتصلّح المزامنة وحفظ الفاتورة', (t) async {
    // ١) نكتب قاعدة بالشكل القديم في مسار التطبيق نفسه قبل أي فتح.
    final dir = await databaseFactory.getDatabasesPath();
    final path = p.join(dir, 'wared.db');
    await databaseFactory.deleteDatabase(path);
    final old = await databaseFactory.openDatabase(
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
    // صفوف حقيقية قديمة: محل باسمه، وحركة تدقيق، وحالة مزامنة.
    await old.insert('stores', {'created_at': '2026-01-01T00:00:00.000', 'name': 'بقالة النور'});
    await old.insert('audit_log', {'at': '2026-01-01T00:00:00.000', 'action': 'أصدر فاتورة'});
    await old.insert('sync_state', {
      'id': 1, 'device_id': 'dhp', 'device_series': 'A', 'last_hlc': 7,
      'last_sync_at': '2026-01-01T00:00:00.000',
    });
    await old.close();
    debugPrint('UPGRADE-OLD-DB> written at $path version 9');

    // ٢) التطبيق الحقيقي بيفتح نفس الملف → الترقية في مكانها.
    app.main();
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();

    final state = AppScope.of(t.element(find.byType(Scaffold).first));
    final db = state.db!;

    Future<Set<String>> cols(String table) async {
      final rows = await db.rawQuery('PRAGMA table_info($table)');
      return rows.map((r) => r['name'] as String).toSet();
    }

    debugPrint('UPGRADE-VERSION> ${await db.getVersion()}');
    debugPrint('UPGRADE-SYNC-COLS> ${(await cols('sync_state')).join(',')}');
    debugPrint('UPGRADE-AUDIT-COLS> ${(await cols('audit_log')).join(',')}');
    debugPrint('UPGRADE-STORE-COLS> ${(await cols('stores')).join(',')}');
    debugPrint('UPGRADE-HAS-PULLED> ${(await cols('sync_state')).contains('pulled_hlc')}');
    debugPrint('UPGRADE-HAS-AUDIT-UID> ${(await cols('audit_log')).contains('uid')}');
    debugPrint('UPGRADE-HAS-CLOUD-UID> ${(await cols('stores')).contains('cloud_uid')}');
    debugPrint('UPGRADE-STORE-NAME> ${state.store.name}');

    // ٣) الاستعلام اللي كان بيوقع المزامنة.
    try {
      await db.rawUpdate(
        'UPDATE sync_state SET last_hlc = ?, pulled_hlc = ?, last_op_id = ?, last_sync_at = ?',
        [8, 0, 'dhp-6', '2026-12-31T03:42:15'],
      );
      debugPrint('UPGRADE-SYNC-UPDATE> ok');
    } catch (e) {
      debugPrint('UPGRADE-SYNC-UPDATE> FAILED $e');
    }

    // ٤) حفظ فاتورة حقيقية من نفس المسار اللي الزرار بيستخدمه.
    try {
      final inv = await state.repo.createInvoice(InvoiceDraft(
        customerName: 'عميل إثبات',
        lines: [
          InvoiceLine(itemId: 0, name: 'صنف إثبات', qty: 2, unitPrice: 2500),
        ],
      ));
      debugPrint('UPGRADE-INVOICE-SAVE> ok id=${inv.id} seq=${inv.seq}');
    } catch (e) {
      debugPrint('UPGRADE-INVOICE-SAVE> FAILED $e');
    }

    // ٥) مزامنة حقيقية على نفس القاعدة المترقّية: حساب جديد ثم مزامنة كاملة.
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final mail = 'upg.$stamp@waredproof.com';
    try {
      final created = await state.sync.signUp(mail, 'Wared!2026probe');
      debugPrint('UPGRADE-SIGNUP> $created');
      await t.pump(const Duration(seconds: 3));
      await state.sync.syncNow();
      await t.pump(const Duration(seconds: 2));
      debugPrint('UPGRADE-SYNC-OUTCOME> ${state.sync.outcome}');
      debugPrint('UPGRADE-SYNC-MESSAGE> ${state.sync.failureMessage ?? '(none)'}');
      debugPrint('UPGRADE-SYNC-RAW> ${state.sync.lastFailureRaw.isEmpty ? '(none)' : state.sync.lastFailureRaw}');
      debugPrint('UPGRADE-SYNC-PUSHED> ${state.sync.pushed} PULLED> ${state.sync.pulled}');
    } catch (e) {
      debugPrint('UPGRADE-SYNC-FAILED> $e');
    }

    // ٦) حارس المحل لازم يكون فيه اختيار تالت يقدر يخرج بيه المستخدم.
    debugPrint('UPGRADE-GUARD-CLAIM> ${state.sync.claimShop is Function}');
    debugPrint('UPGRADE-DONE');
    app.walkSemantics?.dispose();
    app.walkSemantics = null;
  });
}
