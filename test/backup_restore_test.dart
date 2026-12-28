import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/backup.dart';
import 'package:wared/data/db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Database> freshDb() async {
    sqfliteFfiInit();
    return Db.open(path: ':memory:', factory: databaseFactoryFfi);
  }

  test('الملف الغلط بيترفض برسالة عربية مفهومة', () {
    for (final bad in <String>['مش JSON', '{}', '[]', '{"format":"other","tables":[]}']) {
      expect(() => parseBackupJson(bad), throwsA(isA<BackupFormatException>()),
          reason: bad);
    }
  });

  test('قراءة ملف نسخة سليم: الاسم والتاريخ والأرقام', () async {
    final db = await freshDb();
    await db.insert('items', {
      'name': 'سكر',
      'sell_price': 3000,
      'stock': 4,
      'created_at': '2026-12-27T07:00:00.000',
    });
    await db.insert('customers', {
      'name': 'أحمد',
      'created_at': '2026-12-27T07:00:00.000',
    });
    final svc = LocalBackupService(db);
    final tables = await svc.exportTables(kBackupTables);
    final json = buildBackupJson(
        tables: tables, storeName: 'محل نور', exportedAt: DateTime(2026, 12, 27, 6, 30));

    final parsed = parseBackupJson(json);
    expect(parsed.storeName, 'محل نور');
    expect(parsed.exportedAt, DateTime(2026, 12, 27, 6, 30));
    expect(parsed.countOf('items'), 1);
    expect(parsed.countOf('customers'), 1);
    expect(parsed.isEmpty, isFalse);
    await db.close();
  });

  test('الاسترجاع بيرجّع بيانات المحل زي ما كانت وقت النسخة', () async {
    // جهاز المحل القديم: صنفين وعميل وفاتورة
    final oldDb = await freshDb();
    await oldDb.update('stores', {'invoice_seq': 7}, where: 'id = 1');
    final itemId = await oldDb.insert('items', {
      'name': 'أرز',
      'sell_price': 2500,
      'stock': 7,
      'created_at': '2026-12-27T07:00:00.000',
    });
    await oldDb.insert('items', {
      'name': 'زيت',
      'sell_price': 9000,
      'stock': 2,
      'created_at': '2026-12-27T07:05:00.000',
    });
    final customerId = await oldDb.insert('customers', {
      'name': 'أحمد',
      'created_at': '2026-12-27T07:00:00.000',
    });
    await oldDb.insert('invoices', {
      'seq': 7,
      'customer_id': customerId,
      'customer_name': 'أحمد',
      'issued_at': '2026-12-27T07:10:00.000',
      'subtotal': 5000,
      'tax': 0,
      'total': 5000,
    });
    final svcOld = LocalBackupService(oldDb);
    final json = buildBackupJson(
      tables: await svcOld.exportTables(kBackupTables),
      storeName: 'محل نور',
      exportedAt: DateTime(2026, 12, 27, 8),
    );
    await oldDb.close();

    // الجهاز الجديد: فاضي، وفيه صنف واحد اتضاف قبل الاسترجاع
    final newDb = await freshDb();
    await newDb.insert('items', {
      'name': 'شاي',
      'sell_price': 4000,
      'stock': 1,
      'created_at': '2026-12-27T09:00:00.000',
    });

    final counts = await LocalBackupService(newDb).restore(parseBackupJson(json));

    final items = await newDb.query('items', orderBy: 'id');
    expect(items.map((r) => r['name']).toList(), ['أرز', 'زيت'],
        reason: 'المحل بيرجع لحالته وقت النسخة بالظبط');
    expect(counts['items'], 2);
    expect((await newDb.query('invoices')).single['total'], 5000);
    expect((await newDb.query('customers')).single['name'], 'أحمد');
    expect((await newDb.query('items', where: 'id = ?', whereArgs: [itemId])).single['stock'], 7);
    await newDb.close();
  });

  test('رقم آخر فاتورة ميرجعش لورا بعد الاسترجاع', () async {
    final oldDb = await freshDb();
    await oldDb.insert('stores', {
      'id': 1,
      'name': 'محل نور',
      'invoice_seq': 3,
      'created_at': '2026-12-27T07:00:00.000',
    });
    final json = buildBackupJson(
      tables: await LocalBackupService(oldDb).exportTables(kBackupTables),
      storeName: 'محل نور',
      exportedAt: DateTime(2026, 12, 27, 8),
    );
    await oldDb.close();

    final newDb = await freshDb();
    await newDb.insert('stores', {
      'id': 1,
      'name': 'محل نور',
      'invoice_seq': 12,
      'created_at': '2026-12-27T07:00:00.000',
    });
    await LocalBackupService(newDb).restore(parseBackupJson(json));

    final seq = (await newDb.query('stores')).single['invoice_seq'];
    expect(seq, 12, reason: 'أرقام الفواتير متتكررش');
    await newDb.close();
  });

  test('عمود مش موجود في الجدول بيتجاهل ومش بيكسر الاسترجاع', () async {
    final db = await freshDb();
    final json = jsonEncode({
      'app': 'وارد',
      'format': 'wared-backup-1',
      'store_name': 'محل نور',
      'exported_at': '2026-12-27T08:00:00.000',
      'tables': [
        {
          'table': 'items',
          'count': 1,
          'rows': [
            {
              'id': 5,
              'name': 'لبن',
              'sell_price': 1500,
              'stock': 3,
              'created_at': '2026-12-27T07:00:00.000',
              'عمود_جديد': 'قيمة',
            }
          ],
        },
        {
          'table': 'جدول_مش_معروف',
          'count': 1,
          'rows': [
            {'x': 1}
          ],
        },
      ],
    });
    final counts = await LocalBackupService(db).restore(parseBackupJson(json));
    final row = (await db.query('items')).single;
    expect(row['name'], 'لبن');
    expect(row['stock'], 3);
    expect(counts.containsKey('جدول_مش_معروف'), isFalse);
    await db.close();
  });
}
