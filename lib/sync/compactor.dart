import 'compaction.dart';

/// الواجهة اللي الـcompactor بيشتغل عليها — Firestore في الإنتاج، وfake في الاختبار.
abstract class CompactionStore {
  Future<int> opCount();
  Future<int> maxHlc();
  Future<List<DeviceCursor>> devices();
  Future<List<Map<String, dynamic>>> rows(String collection, {int limit = 100000});
  Future<void> writeChunk(String collection, int index, List<Map<String, dynamic>> rows);
  Future<void> writeManifest(String collection,
      {required int watermark, required int chunks, required int count});
  Future<bool> verifySnapshot(String collection, {required int chunks});
  Future<int> pruneOps(int upToHlc);
  Future<void> writeDeviceCursor(String deviceId, int lastHlc);
}

/// ينفّذ الضغط بترتيب آمن: snapshot كامل ومتحقق منه **قبل** أي مسح.
/// أي فشل في أي خطوة = مفيش مسح خالص، والعمليات تفضل زي ما هي للمحاولة الجاية.
class Compactor {
  final CompactionStore store;
  final List<String> collections;
  final int threshold;
  final Duration window;
  final DateTime Function() now;

  Compactor(
    this.store, {
    this.collections = const ['items', 'customers', 'invoices', 'payments', 'stock_moves',
      'expenses', 'shifts', 'audit_log', 'settings'],
    this.threshold = kCompactionThreshold,
    this.window = kDeviceWindow,
    DateTime Function()? clock,
  }) : now = clock ?? DateTime.now;

  Future<CompactionResult> run() async {
    final count = await store.opCount();
    final maxHlc = await store.maxHlc();
    final devices = await store.devices();

    final plan = planCompaction(
      opCount: count,
      maxHlc: maxHlc,
      devices: devices,
      now: now(),
      threshold: threshold,
      window: window,
    );
    if (!plan.canPrune) {
      return CompactionResult(done: false, reason: plan.reason);
    }

    // ١) snapshot لكل collection — لو أي واحدة فشلت، نخرج بدون مسح
    for (final c in collections) {
      try {
        final rows = await store.rows(c);
        final chunks = (rows.length / kSnapshotChunkSize).ceil();
        for (var i = 0; i < chunks; i++) {
          final start = i * kSnapshotChunkSize;
          final end = start + kSnapshotChunkSize;
          await store.writeChunk(c, i, rows.sublist(start, end > rows.length ? rows.length : start));
        }
        // الـmanifest بيتكتب آخر واحد: وجوده = snapshot مكتمل
        await store.writeManifest(c, watermark: plan.watermark, chunks: chunks, count: rows.length);
        final ok = await store.verifySnapshot(c, chunks: chunks);
        if (!ok) {
          return CompactionResult(
              done: false, watermark: plan.watermark, reason: 'التحقق من snapshot "$c" فشل — مفيش مسح');
        }
      } catch (e) {
        return CompactionResult(
            done: false, watermark: plan.watermark, reason: 'فشل snapshot "$c": $e — مفيش مسح');
      }
    }

    // ٢) بعد التحقق بس: مسح العمليات المغطاة
    final pruned = await store.pruneOps(plan.watermark);
    return CompactionResult(
      done: true,
      prunedOps: pruned,
      watermark: plan.watermark,
      reason: plan.reason,
    );
  }

  /// بيتنادى من المزامنة بعد كل دفعة — تلقائي، من غير أي إعداد للمستخدم.
  Future<CompactionResult?> maybeRun() async {
    final count = await store.opCount();
    if (count < threshold) return null;
    return run();
  }
}
