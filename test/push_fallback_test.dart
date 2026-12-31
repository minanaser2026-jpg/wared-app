import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/repo.dart';
import 'package:wared/sync/engine.dart';
import 'package:wared/sync/firestore_remote.dart';
import 'package:wared/sync/handlers.dart';
import 'package:wared/sync/models.dart';
import 'package:wared/sync/outbox.dart';
import 'package:wared/sync/remote.dart';

/// جهاز بيفشل في عملية واحدة بس (زي ما السيرفر بيرفض صف تدقيق بصلاحية ناقصة).
/// قبل الإصلاح: الدفعة كلها كانت بتسقط والمزامنة تقف. بعد الإصلاح: الباقي
/// بيتسجل، والمرفوضة تفضل لوحدها في الطابور.
class PickyRemote extends InMemoryRemote {
  final Set<String> reject = {};
  int batchCalls = 0;

  @override
  Future<Set<String>> pushOps(List<SyncOp> ops) async {
    batchCalls++;
    final ok = <String>{};
    for (final op in ops) {
      if (reject.contains(op.opId)) continue;
      final accepted = await super.pushOps([op]);
      ok.addAll(accepted);
    }
    return ok;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(Database, PickyRemote, SyncEngine, Repo)> setup() async {
    sqfliteFfiInit();
    final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
    await db.insert('sync_state', {
      'id': 1, 'device_id': 'a', 'device_series': 'A', 'last_hlc': 0,
    });
    final remote = PickyRemote();
    final engine = SyncEngine(
      db: db, remote: remote, outbox: Outbox(db), hlc: Hlc(0), handlers: defaultHandlers(),
    );
    engine.deviceId = 'a';
    engine.series = 'A';
    final store = await Repo.loadStore(db);
    final repo = Repo(db, store)..sync = engine;
    return (db, remote, engine, repo);
  }

  test('عملية واحدة مرفوضة ما بتوقفش الطابور: الباقي بيتسجل وتفضل هي لوحدها', () async {
    final (db, remote, engine, repo) = await setup();
    engine.actorUid = 'uid-owner';
    await db.update('stores', {'cloud_uid': 'uid-owner'});

    // ثلاث عمليات: فاتورة + مصروف + صف تدقيق
    await repo.createInvoice(InvoiceDraft(
      customerName: 'عميل',
      lines: [InvoiceLine(itemId: 0, name: 'صنف', qty: 1, unitPrice: 1000)],
    ));
    final before = await Outbox(db).pending();
    expect(before.length, greaterThanOrEqualTo(2));
    final auditOp = before.firstWhere((o) => o.tbl == 'audit_log');

    // السيرفر بيرفض صف التدقيق بس
    remote.reject.add(auditOp.opId);

    await engine.sync();

    final left = await Outbox(db).pending();
    expect(left.map((e) => e.opId), contains(auditOp.opId),
        reason: 'المرفوضة لازم تفضل في الطابور، مش تتعلّم مرفوعة');
    expect(left.length, 1, reason: 'كل العمليات التانية اتسجلت');
    expect(remote.log.map((o) => o.opId), isNot(contains(auditOp.opId)));

    // لما المشكلة تتصلح، المزامنة الجديدة بترفع المتبقي لوحده
    remote.reject.clear();
    await engine.sync();
    expect(await Outbox(db).pending(), isEmpty);
    expect(remote.log.map((o) => o.opId), contains(auditOp.opId));
  });

  test('صف التدقيق بيحمل actor_uid بتاع صاحب الحساب', () async {
    final (db, remote, engine, repo) = await setup();
    engine.actorUid = 'uid-cashier-7';
    await db.update('stores', {'cloud_uid': 'uid-owner'});

    await repo.createInvoice(InvoiceDraft(
      customerName: 'عميل',
      lines: [InvoiceLine(itemId: 0, name: 'صنف', qty: 2, unitPrice: 500)],
    ));
    final ops = await Outbox(db).pending();
    final audit = ops.firstWhere((o) => o.tbl == 'audit_log');
    expect(audit.payload.containsKey('actor_uid'), isFalse,
        reason: 'الحقل ده للمصادقة، مش بيتطبق كعمود عند الجهاز التاني');
    // والاسم المعروض يفضل موجود للعرض بس
    expect(audit.payload['actor'], isA<String>());

    // الهوية بتتحط وقت الرفع: اللي بيوصل السيرفر لازم يقول مين رفعه
    await engine.sync();
    final pushed = remote.log.firstWhere((o) => o.tbl == 'audit_log');
    expect(pushed.actorUid, 'uid-cashier-7',
        reason: 'من غيرها السيرفر مش عارف مين كتب الصف');
  });

  test('جهاز مش بتاع صاحب المحل ما بيسجّلش عملية على مستند المحل', () async {
    final (db, _remote, engine, repo) = await setup();
    await db.update('stores', {'cloud_uid': 'uid-owner'});

    engine.actorUid = 'uid-manager';
    await repo.saveStore(Store.fromMap({
      ...(await db.query('stores', limit: 1)).first,
      'name': 'اسم من جهاز المدير',
    }));
    var ops = await Outbox(db).pending();
    expect(ops.where((o) => o.tbl == 'stores'), isEmpty,
        reason: 'جهاز مش مالك ما يعملش عملية تترفض على السيرفر وتوقف الطابور');

    engine.actorUid = 'uid-owner';
    await repo.saveStore(Store.fromMap({
      ...(await db.query('stores', limit: 1)).first,
      'name': 'اسم من جهاز صاحب المحل',
    }));
    ops = await Outbox(db).pending();
    expect(ops.where((o) => o.tbl == 'stores'), hasLength(1));
  });

  test('الدفعة المرفوضة بتتراجع عملية عملية، والمقبول بيتسجل', () async {
    final ids = ['op-1', 'op-2', 'op-3'];
    final written = <String>[];
    final accepted = await pushSliceWithFallback(
      ids,
      () async => throw StateError('الدفعة كلها مرفوضة'),
      (id) async {
        if (id == 'op-2') throw StateError('مرفوضة');
        written.add(id);
      },
    );
    expect(accepted, {'op-1', 'op-3'});
    expect(written, ['op-1', 'op-3']);
  });
}
