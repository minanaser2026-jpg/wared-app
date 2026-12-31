import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'firestore_compaction.dart';
import 'models.dart';
import 'remote.dart';
import 'snapshot.dart';

/// بيحاول يدفع الدفعة كلها مرة واحدة (أسرع وأرخص). لو الدفعة اتقبلت، كله
/// اتقبل. ولو اتفرضت — عملية واحدة مرفوضة بتسقّط الـbatch كله لأنه atomic —
/// بنحاول كل عملية لوحدها، واللي يترفض بيفضل في الطابور لوحده بدل ما يوقف
/// المزامنة كلها. بيرجّع معرّفات اللي اتقبل فعلاً.
Future<Set<String>> pushSliceWithFallback(
  List<String> ids,
  Future<void> Function() commitBatch,
  Future<void> Function(String id) writeOne,
) async {
  try {
    await commitBatch();
    return ids.toSet();
  } catch (e) {
    debugPrint('PUSH batch failed, retrying op by op: $e');
    final ok = <String>{};
    for (final id in ids) {
      try {
        await writeOne(id);
        ok.add(id);
      } catch (e2) {
        debugPrint('PUSH op $id rejected: $e2');
      }
    }
    return ok;
  }
}


/// إعدادات فايرستور: بنقفل الكاش المحلي (offline persistence) عن قصد.
/// طابورنا المحلي (outbox) هو اللي بيحفظ التعديلات، ولما النت يقطع لازم
/// المزامنة تفشل وتقول للمستخدم بصراحة — مش تنجح من الكاش وتقول «تمت»
/// وهي ما رفعتش حاجة.
void configureFirestore() {
  try {
    FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
  } catch (_) {
    // الإعدادات اتظبطت قبل كده — مش مشكلة
  }
}

/// مزامنة على Firestore: كل عملية مستند مستقل في `stores/{storeId}/sync_ops/{opId}`.
///
/// الـidempotency مجانية هنا: نفس الـopId = نفس المستند، فإعادة الإرسال
/// بتكتب فوق نفس المستند مش بتعمل نسخة تانية.
class FirestoreRemote implements SyncRemote {
  final FirebaseFirestore _db;
  final String storeId;
  final String? deviceId;
  FirestoreRemote(this._db, this.storeId, {this.deviceId});

  FirestoreSnapshotReader get _reader => FirestoreSnapshotReader(_db, storeId);

  /// بيتاح لطبقة الضغط.
  FirebaseFirestore get db => _db;

  CollectionReference<Map<String, dynamic>> get _ops =>
      _db.collection('stores').doc(storeId).collection('sync_ops');

  /// حذف كل شجرة المحل من السحابة: العمليات، الأجهزة، اللقطات وشرائحها،
  /// الأعضاء، وبعدها مستند المحل نفسه. بيرجع عدد المستندات المحذوفة.
  Future<int> deleteStoreTree() async {
    var deleted = 0;
    final root = _db.collection('stores').doc(storeId);

    void log(String m) => debugPrint('DELETE-STEP $m');

    // كل مجموعة لوحدها: لو مجموعة معيّنة اترفضت (قواعد أو مستند مش موجود)
    // بنكمّل الباقي. الحذف النهائي لمستند المحل هو اللي لازم ينجح.
    Future<void> drain(String name, CollectionReference<Map<String, dynamic>> col) async {
      var n = 0;
      try {
        while (true) {
          final page = await col.limit(200).get();
          if (page.docs.isEmpty) break;
          final batch = _db.batch();
          for (final d in page.docs) {
            batch.delete(d.reference);
          }
          await batch.commit();
          n += page.docs.length;
        }
      } on FirebaseException catch (e) {
        log('$name failed code=${e.code} deleted=$n');
        if (e.code != 'permission-denied') rethrow;
      }
      deleted += n;
      log('$name deleted=$n');
    }

    // شرائح اللقطات بتتحفظ جوه _snapshots/manifest/<table>/chunk_xxxx
    final manifestCol = root.collection('_snapshots');
    final tables = <String>{};
    try {
      final manifest = await manifestCol.doc('manifest').get();
      final ch = manifest.data()?['chunks'];
      if (ch is Map) {
        for (final k in ch.keys) {
          tables.add(k.toString());
        }
      }
    } on FirebaseException catch (e) {
      log('manifest failed code=${e.code}');
      if (e.code != 'permission-denied') rethrow;
    }
    for (final t in tables) {
      await drain('_snapshots/manifest/$t', manifestCol.doc('manifest').collection(t));
    }
    await drain('_snapshots', manifestCol);
    await drain('sync_ops', root.collection('sync_ops'));
    await drain('_devices', root.collection('_devices'));
    await drain('members', root.collection('members'));
    try {
      await root.delete();
      deleted++;
      log('store deleted');
    } on FirebaseException catch (e) {
      log('store delete failed code=${e.code}');
      rethrow;
    }
    return deleted;
  }

  @override
  Future<Set<String>> pushOps(List<SyncOp> ops) async {
    final accepted = <String>{};
    if (ops.isEmpty) return accepted;
    // Firestore بيسمح بـ500 عملية في الـbatch — نقسّم على دفعات
    const chunk = 400;
    for (var i = 0; i < ops.length; i += chunk) {
      final slice = ops.sublist(i, i + chunk > ops.length ? ops.length : i + chunk);
      Map<String, dynamic> docFor(SyncOp op) => {
            ...op.toJson(),
            // القواعد بتتحقق من وجود معرّف الجهاز في المستند (بالإنجليزي جمل)
            'deviceId': op.deviceId,
            'server_ts': FieldValue.serverTimestamp(),
          };
      final ok = await pushSliceWithFallback(
        slice.map((e) => e.opId).toList(),
        () async {
          final batch = _db.batch();
          for (final op in slice) {
            batch.set(_ops.doc(op.opId), docFor(op));
          }
          await batch.commit();
        },
        (id) async {
          final op = slice.firstWhere((e) => e.opId == id);
          await _ops.doc(op.opId).set(docFor(op));
        },
      );
      accepted.addAll(ok);
    }
    return accepted;
  }

  @override
  Future<List<SyncOp>> pullOps(int sinceHlc, String sinceOpId, {int limit = 500}) async {
    final snap = await _ops
        .where('hlc', isGreaterThanOrEqualTo: sinceHlc)
        .orderBy('hlc')
        .limit(limit)
        .get();
    final out = <SyncOp>[];
    for (final doc in snap.docs) {
      final op = SyncOp.fromJson(doc.data());
      // مؤشر مركّب: نفس الـhlc ممكن يجي من أكتر من جهاز
      if (op.hlc > sinceHlc || (op.hlc == sinceHlc && op.opId.compareTo(sinceOpId) > 0)) {
        out.add(op);
      }
    }
    out.sort((a, b) {
      final c = a.hlc.compareTo(b.hlc);
      return c != 0 ? c : a.opId.compareTo(b.opId);
    });
    return out;
  }

  @override
  Future<SnapshotInfo?> snapshotInfo() async {
    try {
      return await _reader.info();
    } on FirebaseException catch (e) {
      // القواعد ممكن ترفض مسار _snapshots — الجهاز بيكمل بسحب التاريخ العادي
      if (e.code == 'permission-denied') return null;
      rethrow;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> snapshotRows(String table, {required int chunks}) async {
    try {
      return await _reader.rows(table, chunks: chunks);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return const [];
      rethrow;
    }
  }

  @override
  Future<void> touchDevice(int lastHlc) async {
    final id = deviceId;
    if (id == null) return;
    try {
      await _db.collection('stores').doc(storeId).collection('_devices').doc(id).set({
        'last_hlc': lastHlc,
        'last_seen': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      // سجل الأجهزة مساعد — فشله ما يوقفش المزامنة
      if (e.code != 'permission-denied') rethrow;
    }
  }

  /// يتأكد إن المتجر موجود والعضوية مكتوبة (بيتنادى مرة واحدة بعد أول تسجيل دخول).
  Future<void> ensureStore(String ownerUid) async {
    final ref = _db.collection('stores').doc(storeId);
    var exists = false;
    try {
      final snap = await ref.get();
      exists = snap.exists;
    } on FirebaseException catch (e) {
      // القواعد بترفض القراءة قبل ما العضوية تتكتب — فبنحاول ننشئ المتجر
      if (e.code != 'permission-denied') rethrow;
    }
    if (!exists) {
      try {
        await ref.set({
          'ownerUid': ownerUid,
          'created_at': FieldValue.serverTimestamp(),
          'name': '',
          'country': 'eg',
        });
      } on FirebaseException catch (e) {
        if (e.code != 'already-exists') rethrow;
      }
    }
    await ref.collection('members').doc(ownerUid).set({
      'role': 'owner',
      'added_at': FieldValue.serverTimestamp(),
    });
  }
}
