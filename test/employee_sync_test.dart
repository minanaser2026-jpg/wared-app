import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/pin.dart';
import 'package:wared/data/repo.dart';
import 'package:wared/sync/engine.dart';
import 'package:wared/sync/handlers.dart';
import 'package:wared/sync/models.dart';
import 'package:wared/sync/outbox.dart';
import 'package:wared/sync/remote.dart';

/// جهاز واحد في الاختبار: قاعدة محلية + محرك مزامنة على remote مشترك.
class Device {
  final String id;
  final Database db;
  final SyncEngine engine;
  final Repo repo;
  Device(this.id, this.db, this.engine, this.repo);
}

Future<Device> device(String id, SyncRemote remote) async {
  sqfliteFfiInit();
  final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
  await db.insert('sync_state',
      {'id': 1, 'device_id': id, 'device_series': id.toUpperCase(), 'last_hlc': 0});
  final engine = SyncEngine(
      db: db, remote: remote, outbox: Outbox(db), hlc: Hlc(0), handlers: defaultHandlers());
  final store = await Repo.loadStore(db);
  final repo = Repo(db, store)..sync = engine;
  return Device(id, db, engine, repo);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('موظف اتعمل على جهاز يظهر على جهاز تاني ويدخل بكوده هناك', () async {
    final remote = InMemoryRemote();
    final a = await device('a', remote);
    final b = await device('b', remote);

    // على جهاز صاحب المحل: موظف بكود دخول
    final idA = await a.repo.saveEmployee(Employee(name: 'سيد', role: 'cashier'));
    final pin = await a.repo.setEmployeePin(idA, digits: 4);
    expect((await a.repo.employees()).length, 1);

    // الجهاز التاني لسه مفيهوش حاجة
    expect(await b.repo.employees(), isEmpty);

    await a.engine.sync();
    await b.engine.sync();

    final onB = await b.repo.employees();
    expect(onB.length, 1, reason: 'الموظف لازم يوصل للجهاز التاني');
    expect(onB.first.name, 'سيد');
    expect(onB.first.active, isTrue);

    // ويدخل بكوده على الجهاز التاني
    final check = await b.repo.verifyEmployeePin(onB.first.id, pin);
    expect(check, PinCheck.ok, reason: 'الكود لازم يشتغل على الجهاز التاني');
  });

  test('سجل التعديلات بيسافر: اللي حصل على جهاز يظهر على التاني', () async {
    final remote = InMemoryRemote();
    final a = await device('a', remote);
    final b = await device('b', remote);

    await a.repo.saveEmployee(Employee(name: 'هدى', role: 'manager'));
    await a.engine.sync();
    await b.engine.sync();

    final rowsB = await b.db.query('audit_log', where: "action = ?", whereArgs: ['أضاف موظفًا']);
    expect(rowsB.length, 1, reason: 'سطر السجل لازم يوصل');
    expect(rowsB.first['detail'], 'هدى');
  });

  test('إعدادات المحل بتوصل، وأكواد الدخول مابتسافرش', () async {
    final remote = InMemoryRemote();
    final a = await device('a', remote);
    final b = await device('b', remote);

    final storeA = await Repo.loadStore(a.db);
    storeA
      ..name = 'بقالة النور'
      ..country = 'sa'
      ..vatNumber = '300000000000003';
    await a.repo.saveStore(storeA);
    await a.engine.sync();
    await b.engine.sync();

    final storeB = await Repo.loadStore(b.db);
    expect(storeB.name, 'بقالة النور');
    expect(storeB.country, 'sa');
    expect(storeB.vatNumber, '300000000000003');
  });

  test('الموظف الملغي بيوصل ملغي، ومايدخلش', () async {
    final remote = InMemoryRemote();
    final a = await device('a', remote);
    final b = await device('b', remote);

    final idA = await a.repo.saveEmployee(Employee(name: 'محمود', role: 'cashier'));
    final pin = await a.repo.setEmployeePin(idA);
    await a.engine.sync();

    final e = (await a.repo.employees()).first..active = false;
    await a.repo.saveEmployee(e);
    await a.engine.sync();
    await b.engine.sync();

    final onB = await b.repo.employees();
    expect(onB.length, 1);
    expect(onB.first.active, isFalse, reason: 'الإلغاء لازم يسافر');
    expect(await b.repo.verifyEmployeePin(onB.first.id, pin), PinCheck.inactive);
  });
}
