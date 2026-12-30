import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/pin.dart';
import 'package:wared/data/repo.dart';

/// قفل كود الموظف: ٥ محاولات غلط = ١٠ دقايق، والكود الصح مايفتحش قبل ما القفل يخلص.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  Future<Repo> fresh() async {
    sqfliteFfiInit();
    now = DateTime(2026, 12, 30, 12);
    Repo.clock = () => now;
    final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
    return Repo(db, await Repo.loadStore(db));
  }

  test('٥ محاولات غلط بتقفل الموظف ١٠ دقايق', () async {
    final repo = await fresh();
    final id = await repo.saveEmployee(Employee(name: 'سيد', role: 'cashier'));
    final pin = await repo.setEmployeePin(id);
    final wrong = pin == '0000' ? '1111' : '0000';

    for (var i = 0; i < Repo.pinMaxAttempts; i++) {
      await repo.verifyEmployeePin(id, wrong);
    }
    final locked = await repo.verifyEmployeePin(id, pin);
    expect(locked, PinCheck.locked, reason: 'الكود الصح مرفوض والقفل شغال');
    expect(await repo.employeeLockSeconds(id), greaterThan(9 * 60));

    // بعد ٩ دقايق لسه مقفول
    now = now.add(const Duration(minutes: 9));
    expect(await repo.verifyEmployeePin(id, pin), PinCheck.locked);

    // بعد ١٠ دقايق يفتح
    now = now.add(const Duration(minutes: 2));
    expect(await repo.employeeLockSeconds(id), 0);
    expect(await repo.verifyEmployeePin(id, pin), PinCheck.ok);
  });

  test('أقل من ٥ محاولات مابيقفلش', () async {
    final repo = await fresh();
    final id = await repo.saveEmployee(Employee(name: 'هدى', role: 'cashier'));
    final pin = await repo.setEmployeePin(id);
    final wrong = pin == '0000' ? '1111' : '0000';
    for (var i = 0; i < Repo.pinMaxAttempts - 1; i++) {
      expect(await repo.verifyEmployeePin(id, wrong), PinCheck.wrong);
    }
    expect(await repo.verifyEmployeePin(id, pin), PinCheck.ok);
  });

  test('كود الموظف ٤ أرقام بس', () async {
    final repo = await fresh();
    final id = await repo.saveEmployee(Employee(name: 'محمود', role: 'cashier'));
    final pin = await repo.setEmployeePin(id);
    expect(pin.length, employeePinDigits);
    expect(() => repo.setEmployeePin(id, digits: 6), throwsArgumentError);
  });
}
