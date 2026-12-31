import 'package:flutter_test/flutter_test.dart';
import 'package:wared/sync/compaction.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/sync/compactor.dart';
import 'package:wared/sync/engine.dart';
import 'package:wared/sync/handlers.dart';
import 'package:wared/sync/models.dart';
import 'package:wared/sync/outbox.dart';
import 'package:wared/sync/remote.dart';
import 'package:wared/sync/snapshot.dart';
import 'package:wared/sync/sync_service.dart';

void main() {
  final now = DateTime(2026, 12, 25, 12);

  DeviceCursor dev(String id, int hlc, {int daysAgo = 0}) =>
      DeviceCursor(deviceId: id, lastHlc: hlc, lastSeen: now.subtract(Duration(days: daysAgo)));

  test('أقل من الحد: مفيش ضغط', () {
    final p = planCompaction(opCount: 1999, maxHlc: 5000, devices: [dev('a', 5000)], now: now);
    expect(p.canPrune, isFalse);
    expect(p.reason, contains('أقل من الحد'));
  });

  test('الـwatermark = أبطأ جهاز نشط، مش آخر واحد', () {
    final p = planCompaction(
      opCount: 3000,
      maxHlc: 9000,
      devices: [dev('a', 9000), dev('b', 4000)],
      now: now,
    );
    expect(p.canPrune, isTrue);
    expect(p.watermark, 4000);
  });

  test('جهاز ما زامنش خالص (last_hlc=0) بيمنع المسح تمامًا', () {
    final p = planCompaction(
      opCount: 5000,
      maxHlc: 9000,
      devices: [dev('a', 9000), dev('b', 0)],
      now: now,
    );
    expect(p.canPrune, isFalse);
    expect(p.watermark, 0);
    expect(p.reason, contains('last_hlc=0'));
  });

  test('جهاز ميت (٤٠ يوم) بيخرج من الحساب فما يمنعش الضغط', () {
    final p = planCompaction(
      opCount: 5000,
      maxHlc: 9000,
      devices: [dev('a', 9000), dev('dead', 10, daysAgo: 40)],
      now: now,
    );
    expect(p.canPrune, isTrue);
    expect(p.watermark, 9000);
    expect(p.staleDevices, ['dead']);
  });

  test('جهاز غايب ٢٩ يوم لسه نشط وبيمنع المسح بعده', () {
    final p = planCompaction(
      opCount: 5000,
      maxHlc: 9000,
      devices: [dev('a', 9000), dev('b', 1000, daysAgo: 29)],
      now: now,
    );
    expect(p.canPrune, isTrue);
    expect(p.watermark, 1000);
  });

  test('مفيش أي جهاز نشط: مفيش مسح', () {
    final p = planCompaction(
      opCount: 5000,
      maxHlc: 9000,
      devices: [dev('a', 9000, daysAgo: 60)],
      now: now,
    );
    expect(p.canPrune, isFalse);
    expect(p.reason, contains('مفيش جهاز نشط'));
  });

  test('الـwatermark ما يعديش آخر عملية موجودة', () {
    final p = planCompaction(
      opCount: 5000,
      maxHlc: 3000,
      devices: [dev('a', 9000)],
      now: now,
    );
    expect(p.watermark, 3000);
  });

  test('جهازين الاتنين محدّثين: watermark = maxHlc', () {
    final p = planCompaction(
      opCount: 2500,
      maxHlc: 7000,
      devices: [dev('a', 7000), dev('b', 7000)],
      now: now,
    );
    expect(p.watermark, 7000);
    expect(p.activeDevices.length, 2);
  });
  compactionRunnerTests();
  syncServiceTests();
}

class FakeStore implements CompactionStore {
  int ops;
  int maxH;
  List<DeviceCursor> devs;
  final Map<String, List<Map<String, dynamic>>> data = {};
  final Map<String, int> manifests = {};
  bool verifyOk = true;
  bool chunkFails = false;
  int prunedCalls = 0;
  int prunedUpTo = 0;

  FakeStore(this.ops, this.maxH, this.devs);

  @override
  Future<int> opCount() async => ops;
  @override
  Future<int> maxHlc() async => maxH;
  @override
  Future<List<DeviceCursor>> devices() async => devs;
  @override
  Future<List<Map<String, dynamic>>> rows(String c, {int limit = 100000}) async => data[c] ?? [];
  @override
  Future<void> writeChunk(String c, int i, List<Map<String, dynamic>> rows) async {
    if (chunkFails) throw StateError('شبكة قطعت');
  }

  @override
  Future<void> writeManifest(String c, {required int watermark, required int chunks, required int count}) async {
    manifests[c] = chunks;
  }

  @override
  Future<bool> verifySnapshot(String c, {required int chunks}) async => verifyOk && manifests[c] == chunks;
  @override
  Future<int> pruneOps(int upToHlc) async {
    prunedCalls++;
    prunedUpTo = upToHlc;
    return ops;
  }

  @override
  Future<void> writeDeviceCursor(String id, int hlc) async {}
}

void compactionRunnerTests() {
  final now = DateTime(2026, 12, 25, 12);
  DeviceCursor dev(String id, int hlc, {int daysAgo = 0}) =>
      DeviceCursor(deviceId: id, lastHlc: hlc, lastSeen: now.subtract(Duration(days: daysAgo)));

  test('ضغط ناجح: بيكتب snapshot ويمسح لحد الـwatermark', () async {
    final s = FakeStore(3000, 9000, [dev('a', 9000)]);
    s.data['items'] = [for (var i = 0; i < 3; i++) {'id': '$i'}];
    final r = await Compactor(s, clock: () => now).run();
    expect(r.done, isTrue);
    expect(r.watermark, 9000);
    expect(s.prunedCalls, 1);
    expect(s.prunedUpTo, 9000);
  });

  test('لو التحقق من الـsnapshot فشل: مفيش مسح خالص', () async {
    final s = FakeStore(3000, 9000, [dev('a', 9000)])..verifyOk = false;
    final r = await Compactor(s, clock: () => now).run();
    expect(r.done, isFalse);
    expect(s.prunedCalls, 0, reason: 'ممنوع أي مسح لو التحقق فشل');
  });

  test('لو الكتابة فشلت في النص: مفيش مسح خالص', () async {
    final s = FakeStore(3000, 9000, [dev('a', 9000)])..chunkFails = true;
    s.data['items'] = [{'id': '0'}];
    final r = await Compactor(s, clock: () => now).run();
    expect(r.done, isFalse);
    expect(s.prunedCalls, 0);
  });

  test('جهاز نشط متأخر بيمنع المسح بعده', () async {
    final s = FakeStore(3000, 9000, [dev('a', 9000), dev('b', 5000)]);
    final r = await Compactor(s, clock: () => now).run();
    expect(r.done, isTrue);
    expect(s.prunedUpTo, 5000);
  });

  test('maybeRun مش بيشتغل تحت الحد', () async {
    final s = FakeStore(1999, 9000, [dev('a', 9000)]);
    final r = await Compactor(s, clock: () => now).maybeRun();
    expect(r, isNull);
    expect(s.prunedCalls, 0);
  });

}

void syncServiceTests() {
  test('الضغط بيتشغّل بعد مزامنة ناجحة', () async {
    final remote = InMemoryRemote();
    sqfliteFfiInit();
    final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
    await db.insert('sync_state', {'id': 1, 'device_id': 'a', 'device_series': 'A', 'last_hlc': 0});
    final engine = SyncEngine(
        db: db, remote: remote, outbox: Outbox(db), hlc: Hlc(0), handlers: defaultHandlers());
    var called = 0;
    final svc = SyncService(
      engine: engine,
      db: db,
      storeId: 's1',
      compactor: () async {
        called++;
        return const CompactionResult(done: true, prunedOps: 10, watermark: 99);
      },
    );
    final run = await svc.runOnce();
    expect(called, 1);
    expect(run.compaction?.prunedOps, 10);
  });

  test('لو المزامنة نفسها وقعت، مفيش ضغط', () async {
    final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
    await db.insert('sync_state', {'id': 1, 'device_id': 'a', 'device_series': 'A', 'last_hlc': 0});
    final engine = SyncEngine(
        db: db, remote: _BrokenRemote(), outbox: Outbox(db), hlc: Hlc(0), handlers: defaultHandlers());
    var called = 0;
    final svc = SyncService(engine: engine, db: db, storeId: 's1', compactor: () async {
      called++;
      return null;
    });
    await expectLater(svc.runOnce(), throwsA(anything));
    expect(called, 0, reason: 'مفيش مزامنة = مفيش ضغط');
  });
}

class _BrokenRemote implements SyncRemote {
  @override
  Future<Set<String>> pushOps(List<SyncOp> ops) async => throw StateError('مفيش نت');
  @override
  Future<List<SyncOp>> pullOps(int sinceHlc, String sinceOpId, {int limit = 500}) async =>
      throw StateError('مفيش نت');
  @override
  Future<SnapshotInfo?> snapshotInfo() async => null;
  @override
  Future<List<Map<String, dynamic>>> snapshotRows(String t, {required int chunks}) async => const [];
  @override
  Future<void> touchDevice(int lastHlc) async {}
}
