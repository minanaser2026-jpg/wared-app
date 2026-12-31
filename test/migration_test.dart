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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ترقية قاعدة قديمة: كل صف بياخد uid ثابت مبني على الجهاز', () async {
    sqfliteFfiInit();
    final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
    await db.insert('sync_state', {'id': 1, 'device_id': 'deviceX', 'device_series': 'X', 'last_hlc': 0});

    // صفوف "قديمة" من غير uid (زي اللي كانت موجودة قبل الترقية)
    final itemId = await db.insert('items', {
      'name': 'صنف قديم', 'sell_price': 100, 'stock': 3,
      'created_at': '2026-01-01T00:00:00.000', 'uid': null,
    });
    final custId = await db.insert('customers', {
      'name': 'عميل قديم', 'created_at': '2026-01-01T00:00:00.000', 'uid': null,
    });
    final invId = await db.insert('invoices', {
      'seq': 1, 'issued_at': '2026-01-01T00:00:00.000', 'total': 100, 'uid': null,
    });
    final payId = await db.insert('payments', {
      'customer_id': custId, 'invoice_id': invId, 'amount': 50,
      'paid_at': '2026-01-01T00:00:00.000', 'uid': null,
    });

    await Db.ensureUidColumns(db);

    Future<String?> uidOf(String t, int id) async =>
        (await db.query(t, columns: ['uid'], where: 'id = ?', whereArgs: [id])).first['uid'] as String?;

    expect(await uidOf('items', itemId), 'deviceX-items-$itemId');
    expect(await uidOf('customers', custId), 'deviceX-customers-$custId');
    expect(await uidOf('invoices', invId), 'deviceX-invoices-$invId');
    expect(await uidOf('payments', payId), 'deviceX-payments-$payId');

    // الترقية تانية ما بتغيّرش الهوية
    await Db.ensureUidColumns(db);
    expect(await uidOf('items', itemId), 'deviceX-items-$itemId');
  });

  test('فاتورة قديمة بتتزامن بالـuid الجديد وبتوصل سليمة لجهاز تاني', () async {
    final remote = InMemoryRemote();
    sqfliteFfiInit();
    final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
    await db.insert('sync_state', {'id': 1, 'device_id': 'a', 'device_series': 'A', 'last_hlc': 0});
    final store = await Repo.loadStore(db);
    final engine = SyncEngine(
        db: db, remote: remote, outbox: Outbox(db), hlc: Hlc(0), handlers: defaultHandlers())
      ..deviceId = 'a';
    final repo = Repo(db, store)..sync = engine;
  // جهاز الاختبار = جهاز صاحب المحل: مربوط بحسابه.
  engine.actorUid = 'owner';
  await db.update('stores', {'cloud_uid': 'owner'});


    final itemId = await repo.saveItem(Item(id: 0, name: 'صنف', sellPrice: 1000, stock: 5, unit: 'قطعة'));
    final inv = await repo.createInvoice(InvoiceDraft(
      lines: [InvoiceLine(itemId: itemId, name: 'صنف', qty: 1, unitPrice: 1000)],
      paymentMethod: 'cash',
    ));
    await engine.sync();
    final ops = List<SyncOp>.from(remote.log);
    final invOp = ops.firstWhere((o) => o.tbl == 'invoices');
    expect(invOp.rowId, startsWith('a-invoices-'));
    expect(invOp.payload['uid'], invOp.rowId);
    expect((invOp.payload['lines'] as List).first['item_uid'], startsWith('a-items-'));
    expect(inv.id, greaterThan(0));
  });
}
