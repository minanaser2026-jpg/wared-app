import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/permissions.dart';
import 'package:wared/data/pin.dart';
import 'package:wared/data/repo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Repo> repoWithDb() async {
    sqfliteFfiInit();
    final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
    final store = await Repo.loadStore(db);
    return Repo(db, store);
  }

  group('الأكواد', () {
    test('الكود العشوائي بعدد الأرقام المطلوب ومن غير صفر في الأول', () {
      for (final digits in [4, 6]) {
        for (var i = 0; i < 50; i++) {
          final pin = PinCode.generate(digits);
          expect(pin.length, digits);
          expect(pin.startsWith('0'), isFalse);
          expect(int.tryParse(pin), isNotNull);
        }
      }
    });

    test('البصمة بتختلف باختلاف الملح، والمقارنة بتقبل الصح بس', () {
      final salt1 = PinCode.newSalt();
      final salt2 = PinCode.newSalt();
      expect(salt1, isNot(salt2));
      final h1 = PinCode.hash('1234', salt1);
      expect(h1.length, 64, reason: 'sha256 في صورة hex');
      expect(PinCode.matches('1234', salt1, h1), isTrue);
      expect(PinCode.matches('4321', salt1, h1), isFalse);
      expect(PinCode.matches('1234', salt2, h1), isFalse,
          reason: 'ملح تاني = بصمة تانية');
    });

    test('كل نتيجة تحقق ليها رسالة عربية واضحة', () {
      for (final r in PinCheck.values) {
        if (r == PinCheck.ok) continue;
        expect(r.message.trim(), isNotEmpty);
        expect(RegExp(r'[أ-ي]').hasMatch(r.message), isTrue);
      }
    });
  });

  group('الأدوار والصلاحيات', () {
    test('الأدوار الافتراضية بتتزرع مرة واحدة وبيرجع نفس المعرّف', () async {
      final repo = await repoWithDb();
      await repo.ensureSystemRoles();
      final first = await repo.roleIdForKey('cashier');
      await repo.ensureSystemRoles();
      final second = await repo.roleIdForKey('cashier');
      expect(first, isNotNull);
      expect(second, first, reason: 'مفيش تكرار للأدوار');

      final roles = await repo.db.query('roles', orderBy: 'id');
      expect(roles.length, 3);
      expect(roles.map((r) => r['key']), containsAll(['owner', 'manager', 'cashier']));
    });

    test('صاحب المحل كل الصلاحيات، والمدير ناقص الإدارة، والكاشير بيع بس', () async {
      final repo = await repoWithDb();
      expect(await repo.permissionsOf(null), Perm.owner);

      final manager = await repo.saveEmployee(Employee(name: 'هدى', role: 'manager'));
      final cashier = await repo.saveEmployee(Employee(name: 'سيد', role: 'cashier'));

      final m = await repo.permissionsOf(manager);
      final c = await repo.permissionsOf(cashier);
      expect(m, Perm.manager);
      expect(m, isNot(contains(Perm.staff)));
      expect(m, isNot(contains(Perm.settings)));
      expect(m, isNot(contains(Perm.backup)));
      expect(c, Perm.cashier);
      expect(c, isNot(contains(Perm.profit)));
      expect(c, isNot(contains(Perm.stockEdit)));
    });

    test('الموظف الموقوف مفيش له أي صلاحية', () async {
      final repo = await repoWithDb();
      final id = await repo.saveEmployee(Employee(name: 'سيد', role: 'cashier', active: false));
      expect(await repo.permissionsOf(id), isEmpty);
    });

    test('الصلاحيات الحساسة كلها موجودة في قايمة الصلاحيات', () {
      final keys = {for (final p in Perm.all) p.$1};
      expect(keys.length, 17);
      for (final s in Perm.sensitive) {
        expect(keys, contains(s));
      }
    });
  });

  group('كود الموظف', () {
    test('الكود بيتخزن مبصوم، ومفيش نص صريح في قاعدة البيانات', () async {
      final repo = await repoWithDb();
      final id = await repo.saveEmployee(Employee(name: 'محمود', role: 'cashier'));
      final pin = await repo.setEmployeePin(id, digits: 4);
      expect(pin.length, 4);

      final row = (await repo.db
              .query('employees', where: 'id = ?', whereArgs: [id], limit: 1))
          .first;
      expect(row['pin_hash'], isNot(contains(pin)));
      expect((row['pin_hash'] as String).length, 64);
      expect((row['pin_salt'] as String).isNotEmpty, isTrue);
      expect(row['pin_len'], 4);
    });

    test('الكود الصح بيدخل، والغلط بيترفض', () async {
      final repo = await repoWithDb();
      final id = await repo.saveEmployee(Employee(name: 'محمود', role: 'cashier'));
      final pin = await repo.setEmployeePin(id);

      expect(await repo.verifyEmployeePin(id, pin), PinCheck.ok);
      final wrong = pin == '1111' ? '2222' : '1111';
      expect(await repo.verifyEmployeePin(id, wrong), PinCheck.wrong);
    });

    test('خمس محاولات غلط بتقفل الحساب ١٠ دقايق، والقفل بيفك بعده', () async {
      final repo = await repoWithDb();
      final id = await repo.saveEmployee(Employee(name: 'محمود', role: 'cashier'));
      final pin = await repo.setEmployeePin(id);
      final wrong = pin == '1111' ? '2222' : '1111';

      for (var i = 0; i < 4; i++) {
        expect(await repo.verifyEmployeePin(id, wrong), PinCheck.wrong);
      }
      expect(await repo.verifyEmployeePin(id, wrong), PinCheck.lockedNow,
          reason: 'المحاولة الخامسة بتقفل');
      expect(await repo.verifyEmployeePin(id, pin), PinCheck.locked,
          reason: 'الكود الصح مرفوض وهو مقفول');

      Repo.clock = () => DateTime.now().add(const Duration(minutes: 11));
      addTearDown(() => Repo.clock = DateTime.now);
      expect(await repo.verifyEmployeePin(id, pin), PinCheck.ok,
          reason: 'بعد القفل المؤقت الكود الصح بيدخل');
    });

    test('الموظف الموقوف ومن غير كود ليهم نتيجة واضحة', () async {
      final repo = await repoWithDb();
      final noPin = await repo.saveEmployee(Employee(name: 'هدى', role: 'manager'));
      expect(await repo.verifyEmployeePin(noPin, '1234'), PinCheck.noPin);

      final off = await repo.saveEmployee(Employee(name: 'سيد', role: 'cashier', active: false));
      await repo.setEmployeePin(off);
      expect(await repo.verifyEmployeePin(off, '1234'), PinCheck.inactive);

      expect(await repo.verifyEmployeePin(9999, '1234'), PinCheck.noSuchEmployee);
    });
  });

  group('كود صاحب المحل', () {
    test('بيتظبط مرة وبيتحقق، والغلط بيترفض', () async {
      final repo = await repoWithDb();
      expect(await repo.hasOwnerPin, isFalse);
      final pin = await repo.setOwnerPin();
      expect(pin.length, 6);
      expect(await repo.hasOwnerPin, isTrue);

      expect(await repo.verifyOwnerPin(pin), PinCheck.ok);
      final wrong = pin == '111111' ? '222222' : '111111';
      expect(await repo.verifyOwnerPin(wrong), PinCheck.wrong);
    });

    test('خمس محاولات غلط على كود صاحب المحل بتقفله', () async {
      final repo = await repoWithDb();
      final pin = await repo.setOwnerPin();
      final wrong = pin == '111111' ? '222222' : '111111';
      for (var i = 0; i < 4; i++) {
        expect(await repo.verifyOwnerPin(wrong), PinCheck.wrong);
      }
      expect(await repo.verifyOwnerPin(wrong), PinCheck.lockedNow);
      expect(await repo.verifyOwnerPin(pin), PinCheck.locked);
    });
  });

  group('الأجهزة المعتمدة', () {
    test('جهاز جديد مش معتمد، والاعتماد بيشتغل، والسحب بيوقفه', () async {
      final repo = await repoWithDb();
      expect(await repo.isDeviceApproved('dev-A'), isFalse);

      await repo.approveDevice('dev-A', name: 'تليفون المحل');
      expect(await repo.isDeviceApproved('dev-A'), isTrue);

      final list = await repo.devices();
      expect(list.length, 1);
      expect(list.first['name'], 'تليفون المحل');

      await repo.revokeDevice('dev-A');
      expect(await repo.isDeviceApproved('dev-A'), isFalse);
    });

    test('الاعتماد التاني لنفس الجهاز مابيكررش الصف', () async {
      final repo = await repoWithDb();
      await repo.approveDevice('dev-B', name: 'تابلت');
      await repo.approveDevice('dev-B', name: 'تابلت الكاشير');
      final list = await repo.devices();
      expect(list.length, 1);
      expect(list.first['name'], 'تابلت الكاشير');
    });
  });

  group('سجل التعديلات', () {
    test('السطر بيسجل الموظف والجهاز وقبل وبعد', () async {
      final repo = await repoWithDb();
      final id = await repo.saveEmployee(Employee(name: 'محمود', role: 'cashier'));
      repo.currentEmployeeId = id;
      repo.currentDeviceId = 'dev-A';

      await repo.saveItem(Item(name: 'زيت', sellPrice: 4500, stock: 10));

      final log = (await repo.db.query('audit_log', orderBy: 'id DESC', limit: 1)).first;
      expect(log['actor'], 'محمود', reason: 'السجل بيقول مين عمل العملية');
      expect(log['employee_id'], id);
      expect(log['device_id'], 'dev-A');
      expect(log.containsKey('before_json'), isTrue);
      expect(log.containsKey('after_json'), isTrue);
    });

    test('من غير موظف، السجل بيتكتب باسم صاحب المحل', () async {
      final repo = await repoWithDb();
      await repo.saveItem(Item(name: 'أرز', sellPrice: 3000, stock: 5));
      final log = (await repo.db.query('audit_log', orderBy: 'id DESC', limit: 1)).first;
      expect(log['actor'], 'المالك');
      expect(log['employee_id'], isNull);
    });
  });

  group('الترقية', () {
    test('قاعدة إصدار ١٣ بتترقى لإصدار ١٤ من غير فقد بيانات', () async {
      sqfliteFfiInit();
      final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
      // موظف قديم بالشكل القديم
      final id = await db.insert('employees', {
        'store_id': 1,
        'name': 'سيد القديم',
        'role': 'cashier',
        'active': 1,
        'created_at': '2026-01-01T00:00:00.000',
      });

      await Db.ensureStaffFoundation(db);

      final row =
          (await db.query('employees', where: 'id = ?', whereArgs: [id], limit: 1)).first;
      expect(row['name'], 'سيد القديم');
      expect(row['pin_hash'], '');
      expect(row['failed_attempts'], 0);
      expect(row['locked_until'], isNull);
      // والجداول الجديدة موجودة
      for (final t in ['roles', 'role_permissions', 'devices']) {
        await db.query(t, limit: 1);
      }
    });
  });
}
