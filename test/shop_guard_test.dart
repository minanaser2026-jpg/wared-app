import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/repo.dart';
import 'package:wared/sync/handlers.dart';
import 'package:wared/sync/models.dart';

Future<Database> freshDb() async {
  sqfliteFfiInit();
  return Db.open(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
}

void main() {
  test('ربط الجهاز بحسابه بيتحفظ ويرجع مع المحل', () async {
    final db = await freshDb();
    final store = await Repo.loadStore(db);
    expect(store.cloudUid, '');
    store.cloudUid = 'uid-owner-1';
    await db.update('stores', store.toMap(), where: 'id = ?', whereArgs: [store.id]);
    final again = await Repo.loadStore(db);
    expect(again.cloudUid, 'uid-owner-1');
  });

  test('ربط الجهاز مايسافرش للسحابة مع إعدادات المحل', () async {
    final db = await freshDb();
    final store = await Repo.loadStore(db);
    store.cloudUid = 'uid-owner-1';
    final repo = Repo(db, store);
    await repo.saveStore(store);
    final ops = await db.query('outbox');
    expect(ops.isNotEmpty, true);
    final payload = ops.first['payload'] as String;
    expect(payload.contains('cloud_uid'), false);
  });

  test('اسم محل فاضي في السحابة مايمسحش اسم المحل الحقيقي', () async {
    final db = await freshDb();
    final store = await Repo.loadStore(db);
    store.name = 'بقالة النور';
    store.cloudUid = 'uid-owner-1';
    await db.update('stores', store.toMap(), where: 'id = ?', whereArgs: [store.id]);

    await storeSave()(db, SyncOp(
      opId: 'op-1',
      deviceId: 'dev-b',
      kind: 'op',
      tbl: 'stores',
      rowId: 'x',
      payload: {'name': '', 'country': 'eg', 'cloud_uid': 'uid-other'},
      hlc: 500,
      createdAt: '2026-12-31T00:00:00.000Z',
    ));

    final after = await Repo.loadStore(db);
    expect(after.name, 'بقالة النور', reason: 'الاسم الفاضي مش معلومة');
    expect(after.cloudUid, 'uid-owner-1', reason: 'ربط الجهاز مايتغيّرش من السحابة');
    expect(after.country, 'eg');
  });

  test('اسم محل حقيقي جاي من السحابة بيتطبق', () async {
    final db = await freshDb();
    final store = await Repo.loadStore(db);
    store.name = 'قديم';
    await db.update('stores', store.toMap(), where: 'id = ?', whereArgs: [store.id]);
    await storeSave()(db, SyncOp(
      opId: 'op-2',
      deviceId: 'dev-b',
      kind: 'op',
      tbl: 'stores',
      rowId: 'x',
      payload: {'name': 'بقالة الأمانة', 'country': 'eg'},
      hlc: 600,
      createdAt: '2026-12-31T00:00:00.000Z',
    ));
    final after = await Repo.loadStore(db);
    expect(after.name, 'بقالة الأمانة');
  });
}
