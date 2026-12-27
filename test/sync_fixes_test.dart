import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/sync/engine.dart';
import 'package:wared/sync/handlers.dart';
import 'package:wared/sync/models.dart';
import 'package:wared/sync/outbox.dart';
import 'package:wared/sync/remote.dart';

class Dev {
  final String id;
  final Database db;
  final SyncEngine engine;
  Dev(this.id, this.db, this.engine);
}

Future<Dev> dev(String id, SyncRemote remote) async {
  sqfliteFfiInit();
  final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
  await db.insert('sync_state', {'id': 1, 'device_id': id, 'device_series': id.toUpperCase(), 'last_hlc': 0});
  final engine = SyncEngine(db: db, remote: remote, outbox: Outbox(db), hlc: Hlc(0), handlers: defaultHandlers());
  return Dev(id, db, engine);
}

Future<void> seedItem(Database db, String uid, {double stock = 10, int buy = 0}) async {
  await db.insert('items', {
    'uid': uid,
    'name': 'أرز',
    'sell_price': 2500,
    'buy_price': buy,
    'stock': stock,
    'created_at': DateTime.now().toIso8601String(),
  });
}

Future<int> seedCustomer(Database db, String uid, String name) async {
  return db.insert('customers', {'uid': uid, 'name': name, 'created_at': DateTime.now().toIso8601String()});
}

Future<int> seedDueInvoice(Database db,
    {required String uid, required int seq, required int total, int? customerId}) async {
  return db.insert('invoices', {
    'uid': uid,
    'seq': seq,
    'customer_id': customerId,
    'issued_at': DateTime.now().toIso8601String(),
    'total': total,
    'paid': 0,
    'status': 'due',
    'customer_name': 'أحمد',
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('الدفعة بتوصل للجهاز التاني: صف الدفعة موجود والرصيد اتخصم', () async {
    final remote = InMemoryRemote();
    final a = await dev('a', remote);
    final b = await dev('b', remote);
    for (final d in [a, b]) {
      final custId = await seedCustomer(d.db, 'cust-1', 'أحمد');
      await seedDueInvoice(d.db, uid: 'inv-1', seq: 1, total: 10000, customerId: custId);
    }

    await a.engine.record(deviceId: 'a', kind: 'op', tbl: 'payments', rowId: 'pay-1', payload: {
      'handler': 'payment.record',
      'uid': 'pay-1',
      'customer_uid': 'cust-1',
      'invoice_uid': 'inv-1',
      'amount': 4000,
      'method': 'cash',
      'paid_at': DateTime.now().toIso8601String(),
    });

    await a.engine.sync();
    await b.engine.sync();
    await a.engine.sync();

    final payB = await b.db.query('payments');
    expect(payB.length, 1, reason: 'الدفعة لازم تكون وصلت للجهاز التاني');
    expect(payB.first['amount'], 4000);
    final invB = await b.db.query('invoices', where: 'uid = ?', whereArgs: ['inv-1']);
    expect(invB.first['paid'], 4000, reason: 'الفواتير المستحقة لازم تتخصم من الدفعة');
    expect(invB.first['status'], 'due');
    final invA = await a.db.query('invoices', where: 'uid = ?', whereArgs: ['inv-1']);
    expect(invA.first['paid'], invB.first['paid'], reason: 'الرصيد متساوي على الجهازين');
  });

  test('فاتورة الشراء بتوصل: المخزون وسعر الشراء وحركة المخزون', () async {
    final remote = InMemoryRemote();
    final a = await dev('a', remote);
    final b = await dev('b', remote);
    await seedItem(a.db, 'item-1', stock: 10);
    await seedItem(b.db, 'item-1', stock: 10);

    await a.engine.record(deviceId: 'a', kind: 'op', tbl: 'purchases', rowId: 'pur-1', payload: {
      'handler': 'purchase.save',
      'uid': 'pur-1',
      'supplier': 'تاجر الجملة',
      'at': DateTime.now().toIso8601String(),
      'total': 1500,
      'paid': 1500,
      'method': 'cash',
      'note': '',
      'lines': [
        {'item_uid': 'item-1', 'name': 'أرز', 'qty': 5, 'unit_cost': 300},
      ],
    });

    await a.engine.sync();
    await b.engine.sync();

    final itemB = await b.db.query('items', where: 'uid = ?', whereArgs: ['item-1']);
    expect(itemB.first['stock'], 15, reason: 'المخزون على الجهاز التاني لازم يزيد بكمية الشراء');
    expect(itemB.first['buy_price'], 300);
    expect((await b.db.query('purchases')).length, 1);
    expect((await b.db.query('purchase_lines')).length, 1);
    final movesB = await b.db.query('stock_moves', where: 'reason = ?', whereArgs: ['purchase']);
    expect(movesB.length, 1);
  });

  test('المصروفات بتوصل للجهاز التاني', () async {
    final remote = InMemoryRemote();
    final a = await dev('a', remote);
    final b = await dev('b', remote);
    await a.engine.record(deviceId: 'a', kind: 'op', tbl: 'expenses', rowId: 'exp-1', payload: {
      'handler': 'expense.save',
      'uid': 'exp-1',
      'category': 'إيجار',
      'amount': 50000,
      'paid_at': DateTime.now().toIso8601String(),
      'method': 'cash',
      'note': '',
    });
    await a.engine.sync();
    await b.engine.sync();
    final rows = await b.db.query('expenses');
    expect(rows.length, 1);
    expect(rows.first['category'], 'إيجار');
    expect(rows.first['amount'], 50000);
  });

  test('الوردية بتوصل: الفتح والتقفيل بنفس الأرقام', () async {
    final remote = InMemoryRemote();
    final a = await dev('a', remote);
    final b = await dev('b', remote);
    final opened = DateTime.now().toIso8601String();
    await a.engine.record(deviceId: 'a', kind: 'op', tbl: 'shifts', rowId: 'sh-1', payload: {
      'handler': 'shift.start',
      'uid': 'sh-1',
      'opened_at': opened,
      'opening_cash': 10000,
      'cashier': 'محمد',
      'note': '',
    });
    await a.engine.record(deviceId: 'a', kind: 'op', tbl: 'shifts', rowId: 'sh-1', payload: {
      'handler': 'shift.close',
      'uid': 'sh-1',
      'closed_at': DateTime.now().toIso8601String(),
      'counted_cash': 25000,
      'expected_cash': 20000,
    });
    await a.engine.sync();
    await b.engine.sync();
    final rows = await b.db.query('shifts');
    expect(rows.length, 1);
    expect(rows.first['opening_cash'], 10000);
    expect(rows.first['counted_cash'], 25000);
    expect(rows.first['expected_cash'], 20000);
    expect(rows.first['closed_at'], isNotNull);
  });

  test('حركة المخزون اليدوية بتوصل للجهاز التاني', () async {
    final remote = InMemoryRemote();
    final a = await dev('a', remote);
    final b = await dev('b', remote);
    await seedItem(a.db, 'item-1', stock: 10);
    await seedItem(b.db, 'item-1', stock: 10);
    await a.engine.record(deviceId: 'a', kind: 'op', tbl: 'stock_moves', rowId: 'mv-1', payload: {
      'handler': 'stock.move',
      'item_uid': 'item-1',
      'delta': -3,
      'reason': 'damage',
      'note': 'تالف',
    });
    await a.engine.sync();
    await b.engine.sync();
    final itemB = await b.db.query('items', where: 'uid = ?', whereArgs: ['item-1']);
    expect(itemB.first['stock'], 7);
  });

  test('تعارض ترقيم الفواتير: رقمين مختلفين على الجهازين ونفس المجموعة', () async {
    final remote = InMemoryRemote();
    final a = await dev('a', remote);
    final b = await dev('b', remote);

    await a.engine.record(deviceId: 'a', kind: 'op', tbl: 'invoices', rowId: 'A-1', payload: {
      'handler': 'invoice.issue',
      'uid': 'A-1',
      'seq': 1,
      'total': 100,
      'status': 'paid',
      'lines': const [],
    });
    await b.engine.record(deviceId: 'b', kind: 'op', tbl: 'invoices', rowId: 'B-1', payload: {
      'handler': 'invoice.issue',
      'uid': 'B-1',
      'seq': 1,
      'total': 200,
      'status': 'paid',
      'lines': const [],
    });

    for (var i = 0; i < 3; i++) {
      await a.engine.sync();
      await b.engine.sync();
    }

    Future<List<String>> view(Dev d) async {
      final rows = await d.db.query('invoices', orderBy: 'seq');
      return rows.map((r) => '${r['uid']}=${r['seq']}').toList();
    }

    final va = await view(a);
    final vb = await view(b);
    expect(va.length, 2);
    expect(vb.length, 2);
    expect(va, vb, reason: 'الجهازين لازم يتفقوا على نفس الأرقام');
    final seqs = (await a.db.query('invoices')).map((r) => r['seq']).toList();
    expect(seqs.toSet().length, 2, reason: 'مفيش رقم فاتورة مكرر');
    expect(va, ['A-1=1', 'B-1=2']);
  });
}
