import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/sync/bootstrap.dart';
import 'package:wared/sync/engine.dart';
import 'package:wared/sync/models.dart';
import 'package:wared/sync/outbox.dart';
import 'package:wared/sync/remote.dart';

/// الرفع الأول: الصفوف اللي اتعملت والمحرك مش مربوط لازم تطلع للسحابة كلها،
/// مرة واحدة بالظبط، وإعادة التشغيل مايزودش حاجة.
class Env {
  final Database db;
  final InMemoryRemote remote;
  final SyncEngine engine;
  Env(this.db, this.remote, this.engine);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Env> setup() async {
    sqfliteFfiInit();
    final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
    await db.insert('sync_state', {
      'id': 1,
      'device_id': 'a',
      'device_series': 'A',
      'last_hlc': 0,
    });
    final remote = InMemoryRemote();
    final engine = SyncEngine(db: db, remote: remote, outbox: Outbox(db), hlc: Hlc(0));
    engine.deviceId = 'a';
    engine.series = 'A';
    return Env(db, remote, engine);
  }

  /// صفوف بتتعمل والمحرك مش مربوط — زي ما بيحصل في تليفون بيستخدم التطبيق
  /// قبل ما يسجّل دخول.
  Future<void> seedDetached(Database db) async {
    await db.insert('items', {
      'uid': 'a-items-1',
      'name': 'أرز',
      'sell_price': 2500,
      'stock': 10,
      'created_at': '2026-11-01T10:00:00.000',
    });
    await db.insert('customers', {
      'uid': 'a-customers-1',
      'name': 'أحمد',
      'created_at': '2026-11-01T10:00:00.000',
    });
    final invId = await db.insert('invoices', {
      'uid': 'a-invoices-1',
      'seq': 1,
      'customer_id': 1,
      'customer_name': 'أحمد',
      'issued_at': '2026-11-02T09:15:00.000',
      'subtotal': 5000,
      'tax': 0,
      'total': 5000,
      'paid': 5000,
      'status': 'paid',
    });
    await db.insert('invoice_lines', {
      'invoice_id': invId,
      'item_id': 1,
      'name': 'أرز',
      'qty': 2,
      'unit_price': 2500,
      'line_total': 5000,
    });
    await db.insert('expenses', {
      'uid': 'a-expenses-1',
      'category': 'كهرباء',
      'amount': 1000,
      'paid_at': '2026-11-03T12:00:00.000',
    });
  }

  test('الرفع الأول بيطلّع كل الصفوف مرة واحدة، بتاريخها الأصلي', () async {
    final env = await setup();
    final db = env.db, remote = env.remote, engine = env.engine;
    await seedDetached(db);

    final b = BootstrapUpload(db, engine, series: 'A');
    expect(await b.countRows(), 4); // صنف + عميل + فاتورة + مصروف

    final made = await b.enqueueAll();
    expect(made, greaterThan(0));

    var last = -1;
    final pushed = await b.push(onProgress: (done, total) {
      expect(done, greaterThanOrEqualTo(last));
      expect(total, greaterThanOrEqualTo(done));
      last = done;
    });
    expect(pushed, made);
    expect(remote.log, hasLength(made));

    // كل نوع وصل مرة واحدة
    final byTbl = <String, int>{};
    for (final op in remote.log) {
      byTbl[op.tbl] = (byTbl[op.tbl] ?? 0) + 1;
    }
    expect(byTbl['invoices'], 1);
    expect(byTbl['items'], 1);
    expect(byTbl['customers'], 1);
    expect(byTbl['expenses'], 1);

    // الفاتورة وصلت بتاريخها هي، مش بتاريخ النهاردة
    final inv = remote.log.firstWhere((o) => o.tbl == 'invoices');
    expect(inv.payload['issued_at'], '2026-11-02T09:15:00.000');
    expect(inv.payload['total'], 5000);
    expect((inv.payload['lines'] as List), hasLength(1));
    expect((inv.payload['lines'] as List).first['item_uid'], 'a-items-1');
    expect(inv.payload['customer_uid'], 'a-customers-1');
  });

  test('إعادة الرفع ما بتزوّدش ولا عملية', () async {
    final env = await setup();
    final db = env.db, remote = env.remote, engine = env.engine;
    await seedDetached(db);

    final b = BootstrapUpload(db, engine, series: 'A');
    final made = await b.enqueueAll();
    await b.push();
    expect(remote.log, hasLength(made));

    final again = await b.enqueueAll();
    final pushedAgain = await b.push();
    expect(again, 0);
    expect(pushedAgain, 0);
    expect(remote.log, hasLength(made));
    expect(remote.duplicateAttempts, 0);
  });
}
