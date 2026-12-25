import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:sqflite/sqflite.dart';

import 'compaction.dart';
import 'compactor.dart';
import 'snapshot.dart';

/// الجداول اللي بتتدخل في الـsnapshot (نفس أسماء الجداول المحلية).
const List<String> kSnapshotTables = [
  'items', 'customers', 'invoices', 'invoice_lines', 'payments', 'stock_moves',
  'expenses', 'shifts', 'employees', 'stores', 'settings',
];

/// تنفيذ الضغط على Firestore + قاعدة البيانات المحلية.
///
/// الفكرة: الجهاز اللي بيضغط عنده الحالة الكاملة محليًا (لأن الـwatermark
/// محسوب على أبطأ جهاز نشط، فهو نفسه شايف كل العمليات لحد هناك). فبياخد
/// صفوف جدوله المحلي كما هي — بما فيها المحذوف (tombstone) — ويرفعها snapshot
/// في `_snapshots`، وبعد ما يتأكد إنها اتكتبت واتقرأت بالكامل، بيمسح العمليات
/// القديمة من `sync_ops`. أي فشل قبل التحقق = مفيش مسح.
class FirestoreCompactionStore implements CompactionStore {
  final FirebaseFirestore _db;
  final Database _local;
  final String storeId;

  FirestoreCompactionStore(this._db, this._local, this.storeId);

  DocumentReference<Map<String, dynamic>> get _storeDoc => _db.collection('stores').doc(storeId);
  CollectionReference<Map<String, dynamic>> get _ops => _storeDoc.collection('sync_ops');
  CollectionReference<Map<String, dynamic>> get _devices => _storeDoc.collection('_devices');
  DocumentReference<Map<String, dynamic>> get _manifest => _storeDoc.collection('_snapshots').doc('manifest');
  CollectionReference<Map<String, dynamic>> _chunks(String table) =>
      _storeDoc.collection('_snapshots').doc('manifest').collection(table);

  @override
  Future<int> opCount() async {
    final agg = await _ops.count().get();
    return agg.count ?? 0;
  }

  @override
  Future<int> maxHlc() async {
    final snap = await _ops.orderBy('hlc', descending: true).limit(1).get();
    if (snap.docs.isEmpty) return 0;
    return (snap.docs.first.data()['hlc'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<List<DeviceCursor>> devices() async {
    final snap = await _devices.get();
    final out = <DeviceCursor>[];
    for (final d in snap.docs) {
      final j = d.data();
      final ts = j['last_seen'];
      final seen = ts is Timestamp ? ts.toDate() : DateTime.tryParse('$ts') ?? DateTime(1970);
      out.add(DeviceCursor(
        deviceId: d.id,
        lastHlc: (j['last_hlc'] as num?)?.toInt() ?? 0,
        lastSeen: seen,
      ));
    }
    return out;
  }

  /// الحالة محليًا — مش من السحابة: الجهاز ده عنده كل العمليات لحد الـwatermark.
  @override
  Future<List<Map<String, dynamic>>> rows(String table, {int limit = 100000}) async {
    if (table == 'settings') {
      return (await _local.query('settings')).map((e) => e.cast<String, dynamic>()).toList();
    }
    final r = await _local.query(table, limit: limit);
    return r.map((e) => e.cast<String, dynamic>()).toList();
  }

  @override
  Future<void> writeChunk(String table, int index, List<Map<String, dynamic>> rows) async {
    await _chunks(table).doc('chunk_${index.toString().padLeft(4, '0')}').set({
      'rows': rows.map((r) => _encode(r)).toList(),
    });
  }

  @override
  Future<void> writeManifest(String table,
      {required int watermark, required int chunks, required int count}) async {
    await _manifest.set({
      table: {'watermark': watermark, 'chunks': chunks, 'count': count},
      'watermark': watermark,
      'written_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// التحقق: بنقرا الـmanifest وكل chunk ونعدّ الصفوف. لو الناتج مش مطابق، مفيش مسح.
  @override
  Future<bool> verifySnapshot(String table, {required int chunks}) async {
    final man = await _manifest.get();
    if (!man.exists) return false;
    final perTable = (man.data()?[table] as Map?)?.cast<String, dynamic>();
    if (perTable == null) return false;
    final expectedChunks = (perTable['chunks'] as num?)?.toInt() ?? -1;
    final expectedRows = (perTable['count'] as num?)?.toInt() ?? -1;
    if (expectedChunks != chunks) return false;
    var got = 0;
    for (var i = 0; i < chunks; i++) {
      final c = await _chunks(table).doc('chunk_${i.toString().padLeft(4, '0')}').get();
      if (!c.exists) return false;
      got += ((c.data()?['rows'] as List?) ?? const []).length;
    }
    return got == expectedRows;
  }

  @override
  Future<int> pruneOps(int upToHlc) async {
    if (upToHlc <= 0) return 0;
    var total = 0;
    while (true) {
      final snap = await _ops.where('hlc', isLessThanOrEqualTo: upToHlc).limit(400).get();
      if (snap.docs.isEmpty) break;
      final batch = _db.batch();
      for (final d in snap.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
      total += snap.docs.length;
      if (snap.docs.length < 400) break;
    }
    return total;
  }

  @override
  Future<void> writeDeviceCursor(String deviceId, int lastHlc) async {
    await _devices.doc(deviceId).set({
      'last_hlc': lastHlc,
      'last_seen': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// تشغيل الضغط بعد دفعة مزامنة — تلقائي بالكامل، مفيش زرار ولا إعداد.
  Future<CompactionResult?> maybeCompactAfterSync() async {
    final compactor = Compactor(this);
    return compactor.maybeRun();
  }

  static Map<String, dynamic> _encode(Map<String, dynamic> row) {
    return row.map((k, v) {
      if (v is Timestamp) return MapEntry(k, v.toDate().toIso8601String());
      return MapEntry(k, v);
    });
  }
}

/// قراءة الـsnapshot على جهاز جديد أو جهاز رجع بعد غياب.
class FirestoreSnapshotReader {
  final FirebaseFirestore _db;
  final String storeId;
  FirestoreSnapshotReader(this._db, this.storeId);

  DocumentReference<Map<String, dynamic>> get _manifest =>
      _db.collection('stores').doc(storeId).collection('_snapshots').doc('manifest');

  Future<SnapshotInfo?> info() async {
    final man = await _manifest.get();
    if (!man.exists) return null;
    final j = man.data()!;
    final chunks = <String, int>{};
    var rows = 0;
    for (final e in j.entries) {
      if (e.value is Map && (e.value as Map).containsKey('chunks')) {
        final m = (e.value as Map).cast<String, dynamic>();
        chunks[e.key] = (m['chunks'] as num?)?.toInt() ?? 0;
        rows += (m['count'] as num?)?.toInt() ?? 0;
      }
    }
    return SnapshotInfo(
      watermark: (j['watermark'] as num?)?.toInt() ?? 0,
      chunks: chunks,
      rowCount: rows,
    );
  }

  Future<List<Map<String, dynamic>>> rows(String table, {required int chunks}) async {
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < chunks; i++) {
      final c = await _manifest
          .collection(table)
          .doc('chunk_${i.toString().padLeft(4, '0')}')
          .get();
      if (!c.exists) continue;
      for (final r in ((c.data()?['rows'] as List?) ?? const [])) {
        out.add((r as Map).cast<String, dynamic>());
      }
    }
    return out;
  }
}
