import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/sync/engine.dart';
import 'package:wared/sync/handlers.dart';
import 'package:wared/sync/models.dart';
import 'package:wared/sync/outbox.dart';
import 'package:wared/sync/remote.dart';

/// تاريخ الفاتورة لازم يفضل تاريخها هي، مش تاريخ العملية اللي بتنقلها.
/// ده اللي بيخلّي الرفع الأول (bootstrap) مايحطّش تاريخ النهاردة على كل
/// الفواتير القديمة.
Future<SyncEngine> _engine() async {
  sqfliteFfiInit();
  final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
  await db.insert('sync_state', {
    'id': 1,
    'device_id': 'a',
    'device_series': 'A',
    'last_hlc': 0,
  });
  return SyncEngine(
    db: db,
    remote: InMemoryRemote(),
    outbox: Outbox(db),
    hlc: Hlc(0),
    handlers: defaultHandlers(),
  );
}

SyncOp _invoiceOp({required String uid, required int seq, String? issuedAt}) => SyncOp(
      opId: 'a-$seq',
      deviceId: 'a',
      kind: 'op',
      tbl: 'invoices',
      rowId: uid,
      hlc: seq,
      createdAt: '2026-12-31T02:00:00.000',
      payload: {
        'handler': 'invoice.issue',
        'uid': uid,
        'seq': seq,
        'customer_name': 'أحمد',
        'subtotal': 1000,
        'tax': 0,
        'total': 1000,
        'paid': 1000,
        'status': 'paid',
        if (issuedAt != null) 'issued_at': issuedAt,
        'lines': const [],
      },
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('عملية قديمة بدون issued_at: التاريخ هو وقت العملية زي الأول', () async {
    final e = await _engine();
    await e.apply(_invoiceOp(uid: 'a-invoices-1', seq: 1));
    final rows = await e.db.query('invoices', where: 'uid = ?', whereArgs: ['a-invoices-1']);
    expect(rows, hasLength(1));
    expect(rows.first['issued_at'], '2026-12-31T02:00:00.000');
  });

  test('عملية شايلة issued_at: الفاتورة بتاخد تاريخها الأصلي', () async {
    final e = await _engine();
    await e.apply(_invoiceOp(
      uid: 'a-invoices-2',
      seq: 2,
      issuedAt: '2026-11-02T09:15:00.000',
    ));
    final rows = await e.db.query('invoices', where: 'uid = ?', whereArgs: ['a-invoices-2']);
    expect(rows, hasLength(1));
    expect(rows.first['issued_at'], '2026-11-02T09:15:00.000');
  });
}
