import 'package:sqflite/sqflite.dart';

import 'compaction.dart';
import 'engine.dart';
import 'firestore_compaction.dart';
import 'firestore_remote.dart';
import 'models.dart';

/// نتيجة دورة مزامنة واحدة (اختيارية معاها نتيجة الضغط لو اشتغل).
class SyncRun {
  final SyncResult sync;
  final CompactionResult? compaction;
  const SyncRun(this.sync, [this.compaction]);

  @override
  String toString() => 'SyncRun($sync${compaction == null ? '' : ' + $compaction'})';
}

/// دورة المزامنة الكاملة: سحب/دفع، وبعدها ضغط تلقائي لو العمليات عدّت الحد.
///
/// الضغط مابيتشغّلش غير لما الجهاز يكون أونلاين والمزامنة نجحت، ولازم يكتب
/// الـsnapshot ويقراه كامل قبل أي مسح — أي فشل = مفيش مسح.
class SyncService {
  final SyncEngine engine;
  final Database db;
  final String storeId;

  /// بيتحط في الاختبار أو لما نستخدم مزوّد تاني.
  final Future<CompactionResult?> Function()? compactor;

  SyncService({required this.engine, required this.db, required this.storeId, this.compactor});

  Future<SyncRun> runOnce() async {
    final result = await engine.sync();
    CompactionResult? c;
    final doCompact = compactor ??
        (engine.remote is FirestoreRemote
            ? () => FirestoreCompactionStore(
                    (engine.remote as FirestoreRemote).db, db, storeId)
                .maybeCompactAfterSync()
            : null);
    if (doCompact != null) {
      try {
        c = await doCompact();
      } catch (_) {
        c = null; // فشل الضغط مابيوقفش المزامنة
      }
    }
    return SyncRun(result, c);
  }
}
