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

class Dev {
  final Database db;
  final Repo repo;
  final SyncEngine engine;
  Dev(this.db, this.repo, this.engine);
}

Future<Dev> dev(String id, SyncRemote remote) async {
  sqfliteFfiInit();
  final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
  await db.insert('sync_state', {'id': 1, 'device_id': id, 'device_series': id.toUpperCase(), 'last_hlc': 0});
  final store = await Repo.loadStore(db);
  final engine = SyncEngine(
      db: db, remote: remote, outbox: Outbox(db), hlc: Hlc(0), handlers: defaultHandlers())
    ..deviceId = id
    ..series = id.toUpperCase();
  final repo = Repo(db, store)..sync = engine;
  // جهاز الاختبار = جهاز صاحب المحل: مربوط بحسابه.
  engine.actorUid = 'owner';
  await db.update('stores', {'cloud_uid': 'owner'});

  return Dev(db, repo, engine);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('جهازين يعملوا صنف جديد في نفس اللحظة: لازم صفين مختلفين مش صف واحد مدمج', () async {
    final remote = InMemoryRemote();
    final a = await dev('a', remote);
    final b = await dev('b', remote);

    // الاتنين offline — كل واحد بيبدأ من id = 1 محليًا
    final ida = await a.repo.saveItem(Item(id: 0, name: 'صنف من A', sellPrice: 1000, stock: 5, unit: 'قطعة'));
    final idb = await b.repo.saveItem(Item(id: 0, name: 'صنف من B', sellPrice: 2000, stock: 7, unit: 'قطعة'));
    expect(ida, 1);
    expect(idb, 1, reason: 'الـid المحلي بيتعارض — وده المتوقع، والمهم الـuid');

    // مزامنة الاتنين (A يرفع، B يرفع، وبعدين كل واحد يسحب)
    await a.engine.sync();
    await b.engine.sync();
    await a.engine.sync();
    await b.engine.sync();

    for (final d in [a, b]) {
      final rows = await d.db.query('items', where: 'deleted_at IS NULL', orderBy: 'name');
      final names = rows.map((r) => r['name']).toList();
      expect(rows.length, 2, reason: 'لازم صنفين منفصلين، مش صف واحد');
      expect(names, containsAll(['صنف من A', 'صنف من B']));
      final uids = rows.map((r) => r['uid']).toSet();
      expect(uids.length, 2, reason: 'كل صف له uid مختلف');
    }
  });

  test('جهاز ثالث بياخد الصنفين بهويتين مختلفتين', () async {
    final remote = InMemoryRemote();
    final a = await dev('a', remote);
    final b = await dev('b', remote);
    await a.repo.saveItem(Item(id: 0, name: 'صنف من A', sellPrice: 1000, stock: 5, unit: 'قطعة'));
    await b.repo.saveItem(Item(id: 0, name: 'صنف من B', sellPrice: 2000, stock: 7, unit: 'قطعة'));
    await a.engine.sync();
    await b.engine.sync();

    final c = await dev('c', remote);
    await c.engine.sync();
    final rows = await c.db.query('items', orderBy: 'name');
    expect(rows.length, 2);
    expect(rows.map((r) => r['uid']).toSet().length, 2);
  });

  test('فاتورة من A بتشاور على الصنف الصح عند B (بالـuid مش بالـid)', () async {
    final remote = InMemoryRemote();
    final a = await dev('a', remote);
    final b = await dev('b', remote);

    // B عنده صنف id=1 محليًا، وA عنده صنف مختلف برضه id=1
    final bItem = await b.repo.saveItem(Item(id: 0, name: 'صنف B', sellPrice: 500, stock: 9, unit: 'قطعة'));
    final aItem = await a.repo.saveItem(Item(id: 0, name: 'صنف A', sellPrice: 1500, stock: 20, unit: 'قطعة'));
    expect(aItem, bItem);

    // A يصدر فاتورة على صنفه
    final inv = await a.repo.createInvoice(InvoiceDraft(
      customerName: 'عميل نقدي',
      lines: [InvoiceLine(itemId: aItem, name: 'صنف A', qty: 2, unitPrice: 1500)],
      paymentMethod: 'cash',
    ));
    expect(inv.id, greaterThan(0));

    await a.engine.sync();
    await b.engine.sync();

    // عند B: الفاتورة موجودة، والصنف اللي اتخصم هو صنف A مش صنف B
    final invoices = await b.db.query('invoices');
    expect(invoices.length, 1);
    final lines = await b.db.query('invoice_lines');
    expect(lines.length, 1);
    final itemRows = await b.db.query('items');
    final aRow = itemRows.firstWhere((r) => r['name'] == 'صنف A');
    final bRow = itemRows.firstWhere((r) => r['name'] == 'صنف B');
    expect(lines.first['item_id'], aRow['id'], reason: 'السطر لازم يشاور على صنف A');
    expect((aRow['stock'] as num).toDouble(), 18, reason: 'مخزون A نقص 2');
    expect((bRow['stock'] as num).toDouble(), 9, reason: 'مخزون B ما اتلمسش');
  });
}
