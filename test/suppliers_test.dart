import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/repo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Repo> repoWithDb() async {
    sqfliteFfiInit();
    final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
    final store = await Repo.loadStore(db);
    return Repo(db, store);
  }

  test('المورد بيتسجل مرة واحدة، وفاتورتين لنفس الاسم بيربطوا بنفس المورد', () async {
    final repo = await repoWithDb();

    final p1 = await repo.savePurchase(
      Purchase(supplier: 'شركة الأرز', at: DateTime(2026, 12, 27, 9)),
      [PurchaseLine(itemId: null, name: 'أرز', qty: 10, unitCost: 2000)],
    );
    final p2 = await repo.savePurchase(
      Purchase(supplier: 'شركة الأرز', at: DateTime(2026, 12, 27, 10)),
      [PurchaseLine(itemId: null, name: 'زيت', qty: 2, unitCost: 8000)],
    );

    final suppliers = await repo.suppliers();
    expect(suppliers.length, 1, reason: 'اسم واحد = مورد واحد');
    expect(suppliers.single.name, 'شركة الأرز');

    final ids = await repo.db.query('purchases', columns: ['id', 'supplier_id']);
    final byId = {for (final r in ids) r['id'] as int: r['supplier_id'] as int?};
    expect(byId[p1], isNotNull);
    expect(byId[p1], byId[p2], reason: 'نفس المورد في الفاتورتين');
  });

  test('حساب المورد = الافتتاحي + المشتريات − المدفوع', () async {
    final repo = await repoWithDb();
    final id = await repo.saveSupplier(Supplier(name: 'مورد الخضار', openingBalance: 5000));

    await repo.savePurchase(
      Purchase(supplier: 'مورد الخضار', at: DateTime(2026, 12, 27, 9), paid: 3000),
      [PurchaseLine(itemId: null, name: 'طماطم', qty: 10, unitCost: 500)],
    );
    await repo.savePurchase(
      Purchase(supplier: 'مورد الخضار', at: DateTime(2026, 12, 27, 11), paid: 2000),
      [PurchaseLine(itemId: null, name: 'بطاطس', qty: 5, unitCost: 600)],
    );

    final balances = await repo.supplierBalances();
    // 5000 افتتاحي + (5000 + 3000) مشتريات − (3000 + 2000) مدفوع = 8000
    expect(balances[id], 8000);
  });

  test('شراء بدون مورد ميدخلش في حساب أي مورد', () async {
    final repo = await repoWithDb();
    await repo.savePurchase(
      Purchase(supplier: '', at: DateTime(2026, 12, 27, 9)),
      [PurchaseLine(itemId: null, name: 'شاي', qty: 1, unitCost: 4000)],
    );
    expect(await repo.suppliers(), isEmpty);
    expect(await repo.supplierBalances(), isEmpty);
  });

  test('فاتورة شراء ملغية (محذوفة) ماتحسبش في الحساب', () async {
    final repo = await repoWithDb();
    final id = await repo.saveSupplier(Supplier(name: 'مورد الورق'));
    final pid = await repo.savePurchase(
      Purchase(supplier: 'مورد الورق', at: DateTime(2026, 12, 27, 9)),
      [PurchaseLine(itemId: null, name: 'ورق', qty: 1, unitCost: 1000)],
    );
    expect((await repo.supplierBalances())[id], 1000);

    await repo.db.update('purchases', {'deleted_at': '2026-12-27T10:00:00.000'},
        where: 'id = ?', whereArgs: [pid]);

    expect((await repo.supplierBalances())[id], 0);
  });

  test('ترقية قاعدة قديمة: أسماء الموردين بتتحول لموردين والمشتريات بتتربط', () async {
    sqfliteFfiInit();
    // قاعدة بإصدار ١٢ من غير جدول الموردين — على ملف حقيقي عشان الترقية تشوفه
    final dir = Directory.systemTemp.createTempSync('wared_suppliers');
    final path = '${dir.path}/wared.db';
    final db = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(
          version: 12,
          onCreate: (d, v) async {
            await d.execute('''CREATE TABLE purchases(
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
            )''');
            await d.execute('''CREATE TABLE suppliers_placeholder(id INTEGER)''');
            await d.execute('DROP TABLE suppliers_placeholder');
          },
        ));
    await db.insert('purchases', {
      'supplier': 'مورد الألبان',
      'at': '2026-12-20T09:00:00.000',
      'total': 7000,
      'paid': 2000,
      'created_at': '2026-12-20T09:00:00.000',
    });
    await db.close();

    // فتح القاعدة بنفس المسار بيفتح نسخة ١٣ ويشغّل الترقية
    final upgraded = await Db.open(path: path, factory: databaseFactoryFfi);
    final suppliers = await upgraded.query('suppliers');
    expect(suppliers.length, 1);
    expect(suppliers.single['name'], 'مورد الألبان');
    final purchase = (await upgraded.query('purchases')).single;
    expect(purchase['supplier_id'], suppliers.single['id']);
    await upgraded.close();
    dir.deleteSync(recursive: true);
  });
}
