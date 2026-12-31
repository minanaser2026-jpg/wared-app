import 'dart:convert';

/// عملية واحدة في سجل المزامنة.
/// - `upsert`: تعديل صف (بيانات أساسية: أصناف، عملاء، إعدادات) — آخر تعديل بيفوز.
/// - `delete`: حذف صف (tombstone).
/// - `op`: عملية append-only (فاتورة، حركة مخزون، دفعة، تقفيل وردية) — بتتطبّق مرة واحدة بالـop_id.
class SyncOp {
  final String opId;
  final String deviceId;
  final String kind; // upsert | delete | op
  final String tbl;
  final String rowId;
  final Map<String, dynamic> payload;
  final int hlc;
  final String createdAt;

  /// مين كتب العملية (uid الحساب). بيتحط في مستند العملية على السيرفر عشان
  /// القواعد تتأكد إن صف التدقيق مكتوب بصاحب الحساب نفسه. **مش** جزء من
  /// الـpayload: الـpayload بيتطبق كصف عند الجهاز التاني، والحقل ده للمصادقة بس.
  final String actorUid;

  const SyncOp({
    required this.opId,
    required this.deviceId,
    required this.kind,
    required this.tbl,
    required this.rowId,
    required this.payload,
    required this.hlc,
    required this.createdAt,
    this.actorUid = '',
  });

  /// نسخة من العملية بهوية الكاتب الحالية. الهوية بتتحط وقت الرفع مش وقت
  /// الحفظ: العملية ممكن تتكتب والتطبيق مش مسجّل دخول، والمهم مين رفعها.
  SyncOp withActor(String uid) => SyncOp(
        opId: opId,
        deviceId: deviceId,
        kind: kind,
        tbl: tbl,
        rowId: rowId,
        payload: payload,
        hlc: hlc,
        createdAt: createdAt,
        actorUid: uid,
      );

  Map<String, dynamic> toJson() => {
        'op_id': opId,
        'device_id': deviceId,
        'kind': kind,
        'tbl': tbl,
        'row_id': rowId,
        'payload': payload,
        'hlc': hlc,
        'created_at': createdAt,
        'actor_uid': actorUid,
      };

  static SyncOp fromJson(Map<String, dynamic> j) => SyncOp(
        opId: j['op_id'] as String,
        deviceId: j['device_id'] as String,
        kind: j['kind'] as String,
        tbl: j['tbl'] as String,
        rowId: j['row_id'] as String,
        payload: (j['payload'] is String)
            ? jsonDecode(j['payload'] as String) as Map<String, dynamic>
            : (j['payload'] as Map).cast<String, dynamic>(),
        hlc: (j['hlc'] as num).toInt(),
        createdAt: j['created_at'] as String,
        actorUid: (j['actor_uid'] as String?) ?? '',
      );

  @override
  String toString() => 'SyncOp($kind $tbl/$rowId hlc=$hlc dev=$deviceId)';
}

/// ساعة منطقية: تزيد مع كل عملية محلية، وبتتظبط بأكبر قيمة جاية من السحابة.
/// الغرض: ترتيب التعديلات بدون الاعتماد على ساعة الجهاز (اللي ممكن تكون غلط).
class Hlc {
  int _value;
  Hlc(this._value);

  int get value => _value;

  int next() => ++_value;

  void observe(int remote) {
    if (remote > _value) _value = remote;
  }
}

class SyncResult {
  final int pushed;
  final int snapshotRows;
  final int pulled;
  final int applied;
  final int skipped;
  const SyncResult(
      {this.pushed = 0, this.pulled = 0, this.applied = 0, this.skipped = 0, this.snapshotRows = 0});

  @override
  String toString() =>
      'SyncResult(pushed=$pushed pulled=$pulled applied=$applied skipped=$skipped snapshot=$snapshotRows)';
}
