import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/repo.dart';
import 'package:wared/sync/engine.dart';
import 'package:wared/sync/handlers.dart';
import 'package:wared/sync/models.dart';
import 'package:wared/sync/outbox.dart';
import 'package:wared/sync/remote.dart';

Future<(Database, Repo, SyncEngine)> dev(String id, SyncRemote remote) async {
  sqfliteFfiInit();
  final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
  await db.insert('sync_state', {'id': 1, 'device_id': id, 'device_series': id.toUpperCase(), 'last_hlc': 0});
  final store = await Repo.loadStore(db);
  final engine = SyncEngine(db: db, remote: remote, outbox: Outbox(db), hlc: Hlc(0), handlers: defaultHandlers())
    ..deviceId = id
    ..series = id.toUpperCase();
  final repo = Repo(db, store)..sync = engine;
  return (db, repo, engine);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('تشخيص 2', () async {
    final remote = InMemoryRemote();
    final (dba, ra, ea) = await dev('a', remote);
    final (dbb, rb, eb) = await dev('b', remote);
    await ra.saveItem(Item(id: 0, name: 'صنف من A', sellPrice: 1000, stock: 5, unit: 'قطعة'));
    await rb.saveItem(Item(id: 0, name: 'صنف من B', sellPrice: 2000, stock: 7, unit: 'قطعة'));
    await ea.sync();
    await eb.sync();
    await ea.sync();
    await eb.sync();
    for (final e in [['A', dba], ['B', dbb]]) {
      final db = e[1] as Database;
      final rows = await db.query('items');
      final st = await db.query('sync_state');
      // ignore: avoid_print
      print('DIAG2 ${e[0]} items=${rows.map((r) => "${r['id']}:${r['uid']}:${r['name']}").join(' | ')} state=${st.map((r) => "pulled=${r['pulled_hlc']} hlc=${r['last_hlc']} opid=${r['last_op_id']}").join()}');
    }
    // ignore: avoid_print
    print('DIAG2 ops=${remote.log.map((o) => "${o.deviceId}/${o.tbl}/${o.rowId}@${o.hlc}").join(', ')}');
  });
}
