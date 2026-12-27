import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/backup.dart';
import 'package:wared/data/db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('النسخة الاحتياطية بتطلع كل الجداول وفيها رأس واضح', () async {
    sqfliteFfiInit();
    final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
    await db.insert('items', {
      'name': 'أرز',
      'sell_price': 2500,
      'stock': 7,
      'created_at': DateTime.now().toIso8601String(),
    });
    final svc = LocalBackupService(db);
    final tables = await svc.exportTables(kBackupTables);
    final json = buildBackupJson(
        tables: tables, storeName: 'محل نور', exportedAt: DateTime(2026, 12, 27, 6, 30));
    final map = jsonDecode(json) as Map<String, dynamic>;
    expect(map['app'], 'وارد');
    expect(map['format'], 'wared-backup-1');
    expect(map['store_name'], 'محل نور');
    expect(map['exported_at'], startsWith('2026-12-27T06:30'));
    final list = (map['tables'] as List).cast<Map<String, dynamic>>();
    expect(list.map((t) => t['table']).toList(), kBackupTables);
    final items = list.firstWhere((t) => t['table'] == 'items');
    expect(items['count'], 1);
    final row = (items['rows'] as List).first as Map<String, dynamic>;
    expect(row['name'], 'أرز');
    expect(row['stock'], 7);
    // الملف لازم يكون JSON صالح ومقروء
    expect(json.contains('\n'), isTrue);
  });
}
