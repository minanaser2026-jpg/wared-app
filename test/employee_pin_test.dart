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

  test('الموظف الجديد بياخد كود من ٤ أرقام، ومحدش بيشارك نفس الكود', () async {
    final repo = await repoWithDb();
    final ids = <int>[];
    for (final name in ['محمود', 'هدى', 'سيد', 'نادية']) {
      ids.add(await repo.saveEmployee(Employee(name: name)));
    }
    final all = await repo.employees();
    expect(all.length, 4);
    for (final e in all) {
      expect(e.pin.length, 4, reason: 'كل موظف له كود من ٤ أرقام');
      expect(int.tryParse(e.pin), isNotNull);
    }
    expect(all.map((e) => e.pin).toSet().length, 4, reason: 'الأكواد مختلفة');
  });

  test('الدخول بالكود بيلاقي الموظف الصح، والموقوف مايدخلش', () async {
    final repo = await repoWithDb();
    final id = await repo.saveEmployee(Employee(name: 'هدى', role: 'manager', canSeeProfit: true));
    final e = (await repo.employees()).first;

    final found = await repo.employeeByPin(e.pin);
    expect(found, isNotNull);
    expect(found!.id, id);
    expect(found.canSeeProfit, isTrue);

    // موقوف: الكود مايفتحش
    e.active = false;
    await repo.saveEmployee(e);
    expect(await repo.employeeByPin(e.pin), isNull);

    // كود غلط أو ناقص
    expect(await repo.employeeByPin('0000'), isNull);
    expect(await repo.employeeByPin('12'), isNull);
  });

  test('الكود بيفضل زي ما هو لما نعدّل صلاحيات الموظف', () async {
    final repo = await repoWithDb();
    await repo.saveEmployee(Employee(name: 'سيد'));
    final e = (await repo.employees()).first;
    final pin = e.pin;

    e.canDiscountOver10 = true;
    await repo.saveEmployee(e);

    final again = (await repo.employees()).first;
    expect(again.pin, pin);
    expect(again.canDiscountOver10, isTrue);
  });

  test('كود جديد لموظف نسي كوده', () async {
    final repo = await repoWithDb();
    await repo.saveEmployee(Employee(name: 'نادية'));
    final before = (await repo.employees()).first.pin;
    final id = (await repo.employees()).first.id;

    final after = await repo.resetEmployeePin(id);
    expect(after.length, 4);
    expect(after, isNot(before));
    expect(await repo.employeeByPin(after), isNotNull);
    expect(await repo.employeeByPin(before), isNull);
  });

  test('ترقية قاعدة قديمة: عمود الكود بيتضاف والموظفين القدام بيفضلوا موجودين', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('wared_pin');
    final path = '${dir.path}/old.db';

    // قاعدة كاملة بنسخة ١٤، وبعدين بنرجّعها لنسخة ١٣ (من غير عمود الكود)
    // عشان نجرّب الترقية الحقيقية.
    final v14 = await Db.open(path: path, factory: databaseFactoryFfi);
    await v14.insert('employees', {
      'name': 'موظف قديم',
      'created_at': DateTime(2026, 1, 1).toIso8601String(),
    });
    try {
      await v14.execute('ALTER TABLE employees DROP COLUMN pin');
    } catch (_) {
      // نسخة SQLite قديمة: نعيد بناء الجدول من غير العمود
      await v14.execute('ALTER TABLE employees RENAME TO employees_old');
      await v14.execute('''CREATE TABLE employees(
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
      )''');
      await v14.execute('''INSERT INTO employees(id, store_id, name, role, active,
        can_invoice, can_return, can_see_profit, can_discount_over_10, created_at)
        SELECT id, store_id, name, role, active, can_invoice, can_return,
        can_see_profit, can_discount_over_10, created_at FROM employees_old''');
      await v14.execute('DROP TABLE employees_old');
    }
    await v14.execute('PRAGMA user_version = 13');
    await v14.close();

    final db = await Db.open(path: path, factory: databaseFactoryFfi);
    final rows = await db.query('employees');
    expect(rows.length, 1);
    expect(rows.first['name'], 'موظف قديم');
    expect(rows.first['pin'], '');

    final repo = Repo(db, await Repo.loadStore(db));
    final e = (await repo.employees()).first;
    expect(e.hasPin, isFalse);
    final pin = await repo.resetEmployeePin(e.id);
    expect(pin.length, 4);
    expect((await repo.employeeByPin(pin))?.name, 'موظف قديم');

    await dir.delete(recursive: true);
  });
}
