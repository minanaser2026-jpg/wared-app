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

class Device {
  final String id;
  final Database db;
  final SyncEngine engine;
  final Outbox outbox;
  Device(this.id, this.db, this.engine, this.outbox);
}

Future<Device> device(String id, SyncRemote remote) async {
  sqfliteFfiInit();
  final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
  await db.insert('sync_state', {'id': 1, 'device_id': id, 'device_series': id.toUpperCase(), 'last_hlc': 0});
  final hlc = Hlc(0);
  final outbox = Outbox(db);
  final engine = SyncEngine(db: db, remote: remote, outbox: outbox, hlc: hlc, handlers: defaultHandlers());
  return Device(id, db, engine, outbox);
}

Future<void> seedItem(Database db, String id, String name, int price) async {
  await db.insert('items', {
    'id': id,
    'name': name,
    'sell_price': price,
    'stock': 10,
    'created_at': DateTime.now().toIso8601String(),
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('الدفع idempotent: نفس العملية لو اتبعتت مرتين تتطبق مرة واحدة', () async {
    final remote = InMemoryRemote();
    final a = await device('a', remote);
    await seedItem(a.db, '1', 'أرز', 25);
    await a.engine.record(
        deviceId: 'a', kind: 'upsert', tbl: 'items', rowId: '1', payload: {'name': 'أرز مصري', 'sell_price': 27});

    await a.engine.sync();
    expect(await a.outbox.pending(), isEmpty);
    final ops = List<SyncOp>.from(remote.log);
    await remote.pushOps(ops);
    expect(remote.duplicateAttempts, greaterThan(0));
    expect(remote.log.length, 1);
  });

  test('آخر تعديل بيفوز على البيانات الأساسية', () async {
    final remote = InMemoryRemote();
    final a = await device('a', remote);
    final b = await device('b', remote);
    await seedItem(a.db, '1', 'أرز', 25);
    await seedItem(b.db, '1', 'أرز', 25);

    await a.engine.record(deviceId: 'a', kind: 'upsert', tbl: 'items', rowId: '1', payload: {'sell_price': 30});
    await a.engine.sync();
    await b.engine.sync();

    await b.engine.record(deviceId: 'b', kind: 'upsert', tbl: 'items', rowId: '1', payload: {'name': 'أرز فاخر'});
    await b.engine.sync();
    await a.engine.sync();

    final ra = await a.db.query('items', where: 'id = ?', whereArgs: ['1']);
    final rb = await b.db.query('items', where: 'id = ?', whereArgs: ['1']);
    expect(ra.first['name'], 'أرز فاخر');
    expect(rb.first['name'], 'أرز فاخر');
    expect(ra.first['sell_price'], 30);
  });

  test('الفواتير append-only: جهازين offline يعملوا فاتورة، الاتنين بتوصلوا', () async {
    final remote = InMemoryRemote();
    final a = await device('a', remote);
    final b = await device('b', remote);

    await a.engine.record(deviceId: 'a', kind: 'op', tbl: 'invoices', rowId: 'A-0001', payload: {
      'handler': 'invoice.issue',
      'series': 'A',
      'seq': 1,
      'total': 100,
      'lines': [
        {'item_id': '1', 'qty': 2, 'price': 50}
      ],
    });
    await b.engine.record(deviceId: 'b', kind: 'op', tbl: 'invoices', rowId: 'B-0001', payload: {
      'handler': 'invoice.issue',
      'series': 'B',
      'seq': 1,
      'total': 60,
      'lines': [
        {'item_id': '1', 'qty': 1, 'price': 60}
      ],
    });

    await a.engine.sync();
    await b.engine.sync();
    await a.engine.sync();
    await b.engine.sync();

    for (final d in [a, b]) {
      final inv = await d.db.query('invoices', orderBy: 'seq');
      expect(inv.length, 2, reason: 'الجهاز ${d.id} لازم يشوف الفاتورتين');
      // مفيش رقمين متساويين: اللي بيكسب بيفضل، والتاني بياخد الرقم اللي بعده،
      // والقاعدة واحدة عند الجهازين فالنتيجة متطابقة.
      expect(inv.map((r) => r['seq']).toSet().length, 2, reason: 'أرقام الفواتير لازم تكون فريدة');
      expect(inv.map((r) => '${r['device_id']}-${r['seq']}').toList(), ['a-1', 'b-2']);
    }
  });

  test('المخزون: خصمين متزامنين على نفس الصنف الاتنين بيتطبقوا', () async {
    final remote = InMemoryRemote();
    final a = await device('a', remote);
    final b = await device('b', remote);
    await seedItem(a.db, '1', 'أرز', 25);
    await seedItem(b.db, '1', 'أرز', 25);

    await a.engine.record(deviceId: 'a', kind: 'op', tbl: 'stock_moves', rowId: 'm1', payload: {
      'handler': 'stock.move',
      'item_id': '1',
      'delta': -1,
    });
    await b.engine.record(deviceId: 'b', kind: 'op', tbl: 'stock_moves', rowId: 'm2', payload: {
      'handler': 'stock.move',
      'item_id': '1',
      'delta': -1,
    });

    await a.engine.sync();
    await b.engine.sync();
    await a.engine.sync();
    await b.engine.sync();

    for (final d in [a, b]) {
      final it = await d.db.query('items', where: 'id = ?', whereArgs: ['1']);
      expect((it.first['stock'] as num).toDouble(), 8, reason: 'الجهاز ${d.id}: خصمين لازم ينزلوا الرصيد لـ8');
      expect((await d.db.query('stock_moves')).length, 2);
    }
  });

  test('الفاتورة الحقيقية من Repo بتتسجل في الـoutbox كعملية append-only', () async {
    final remote = InMemoryRemote();
    final a = await device('a', remote);
    a.engine.deviceId = 'a';
    a.engine.series = 'A';
    final store = await Repo.loadStore(a.db);
    store.name = 'بقالة النور';
    final repo = Repo(a.db, store)..sync = a.engine;

    await repo.saveItem(Item(id: 0, name: 'أرز', sellPrice: 2500, stock: 10, unit: 'كجم'));
    final items = await a.db.query('items');
    final itemId = items.first['id'] as int;

    final inv = await repo.createInvoice(InvoiceDraft(
      lines: [InvoiceLine(itemId: itemId, name: 'أرز', qty: 2, unitPrice: 2500)],
    ));

    final pending = await a.outbox.pending();
    expect(pending.length, greaterThanOrEqualTo(2)); // صنف + فاتورة
    final invoiceOp = pending.firstWhere((o) => o.kind == 'op');
    expect(invoiceOp.payload['handler'], 'invoice.issue');
    expect(invoiceOp.payload['series'], 'A');
    expect(invoiceOp.payload['seq'], inv.seq);

    // والفاتورة نفسها اتخصم مخزونها مرة واحدة
    final after = await a.db.query('items', where: 'id = ?', whereArgs: [itemId]);
    expect((after.first['stock'] as num).toDouble(), 8);
  });

  test('الحذف (tombstone) بيكسب لو مفيش تعديل أحدث', () async {
    final remote = InMemoryRemote();
    final a = await device('a', remote);
    final b = await device('b', remote);
    await seedItem(a.db, '1', 'أرز', 25);
    await seedItem(b.db, '1', 'أرز', 25);

    await a.engine.record(deviceId: 'a', kind: 'delete', tbl: 'items', rowId: '1', payload: {});
    await a.engine.sync();
    await b.engine.sync();

    final rb = await b.db.query('items', where: 'id = ?', whereArgs: ['1']);
    expect(rb.first['deleted_at'], isNotNull);
  });
}
