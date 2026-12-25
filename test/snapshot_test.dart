import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/sync/engine.dart';
import 'package:wared/sync/handlers.dart';
import 'package:wared/sync/models.dart';
import 'package:wared/sync/outbox.dart';
import 'package:wared/sync/remote.dart';
import 'package:wared/sync/snapshot.dart';

Future<({Database db, SyncEngine engine})> dev(String id, SyncRemote remote) async {
  sqfliteFfiInit();
  final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
  await db.insert('sync_state', {'id': 1, 'device_id': id, 'device_series': id.toUpperCase(), 'last_hlc': 0});
  final engine = SyncEngine(
      db: db, remote: remote, outbox: Outbox(db), hlc: Hlc(0), handlers: defaultHandlers());
  return (db: db, engine: engine);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('جهاز جديد بيقرا الـsnapshot بدل ما يعيد تشغيل تاريخ اتمسح', () async {
    final remote = InMemoryRemote();
    // التاريخ اتمسح بعد snapshot watermark = 5000
    remote.snap = const SnapshotInfo(watermark: 5000, chunks: {'items': 1, 'customers': 1});
    remote.snapRows['items'] = [
      {'id': '1', 'name': 'أرز', 'sell_price': 25, 'stock': 10, 'hlc': 4000,
        'created_at': '2026-12-01T10:00:00.000', 'updated_at': '2026-12-01T10:00:00.000', 'deleted_at': null},
      {'id': '2', 'name': 'سكر', 'sell_price': 40, 'stock': 4, 'hlc': 4500,
        'created_at': '2026-12-01T10:00:00.000', 'updated_at': '2026-12-01T10:00:00.000', 'deleted_at': null},
    ];
    remote.snapRows['customers'] = [
      {'id': 2, 'name': 'عميل نقدي', 'hlc': 3000, 'created_at': '2026-12-01T10:00:00.000'},
    ];

    final b = await dev('b', remote);
    final r = await b.engine.sync();

    expect(r.pulled, 0, reason: 'مفيش عمليات في السجل — التاريخ اتمسح');
    expect(r.snapshotRows, 3);
    final items = await b.db.query('items', orderBy: 'id');
    expect(items.length, 2);
    expect(items.first['name'], 'أرز');
    final state = await b.db.query('sync_state', where: 'id = 1');
    expect((state.first['last_hlc'] as num).toInt(), 5000);
  });

  test('بعد الـsnapshot بيكمل من العمليات الجديدة فقط', () async {
    final remote = InMemoryRemote();
    remote.snap = const SnapshotInfo(watermark: 5000, chunks: {'items': 1});
    remote.snapRows['items'] = [
      {'id': '1', 'name': 'أرز', 'sell_price': 25, 'stock': 10, 'hlc': 4000,
        'created_at': '2026-12-01T10:00:00.000'},
    ];
    // عملية أحدث من الـwatermark
    await remote.pushOps([
      SyncOp(opId: 'a-6001', deviceId: 'a', kind: 'upsert', tbl: 'items', rowId: '1',
        payload: {'name': 'أرز فاخر', 'sell_price': 30}, hlc: 6001, createdAt: '2026-12-02T10:00:00.000'),
    ]);

    final b = await dev('b', remote);
    final r = await b.engine.sync();
    expect(r.snapshotRows, 1);
    expect(r.applied, 1);
    final row = (await b.db.query('items', where: 'id = ?', whereArgs: ['1'])).first;
    expect(row['name'], 'أرز فاخر');
  });

  test('الصف المحلي الأحدث ما بيتمسحش بالـsnapshot', () async {
    final remote = InMemoryRemote();
    remote.snap = const SnapshotInfo(watermark: 5000, chunks: {'items': 1});
    remote.snapRows['items'] = [
      {'id': '1', 'name': 'اسم قديم', 'sell_price': 25, 'stock': 10, 'hlc': 3000,
        'created_at': '2026-12-01T10:00:00.000'},
    ];

    final b = await dev('b', remote);
    await b.db.insert('items', {
      'id': '1', 'name': 'اسم أحدث محليًا', 'sell_price': 33, 'stock': 7, 'hlc': 9000,
      'created_at': '2026-12-01T10:00:00.000',
    });
    await b.engine.sync();
    final row = (await b.db.query('items', where: 'id = ?', whereArgs: ['1'])).first;
    expect(row['name'], 'اسم أحدث محليًا', reason: 'الـLWW بيحمي المحلي الأحدث');
  });

  test('جهاز مؤشره أحدث من الـwatermark ما بيقراش snapshot', () async {
    final remote = InMemoryRemote();
    remote.snap = const SnapshotInfo(watermark: 5000, chunks: {'items': 1});
    remote.snapRows['items'] = [
      {'id': 'x', 'name': 'من الsnapshot', 'hlc': 100, 'created_at': '2026-12-01T10:00:00.000'},
    ];
    final b = await dev('b', remote);
    await b.db.update('sync_state', {'last_hlc': 8000});
    b.engine.hlc.observe(8000);
    final r = await b.engine.sync();
    expect(r.snapshotRows, 0);
    expect(await b.db.query('items'), isEmpty);
  });
}
