/// بيانات الـsnapshot اللي الجهاز الجديد (أو الراجع بعد غياب) بيقراها بدل
/// ما يعيد تشغيل كل التاريخ من أول يوم.
class SnapshotInfo {
  final int watermark; // كل العمليات لحد الـhlc ده اتلخصت في الـsnapshot
  final Map<String, int> chunks; // اسم الجدول -> عدد الـchunks
  final int rowCount;
  const SnapshotInfo({required this.watermark, required this.chunks, this.rowCount = 0});

  Map<String, dynamic> toJson() => {
        'watermark': watermark,
        'chunks': chunks,
        'row_count': rowCount,
      };

  static SnapshotInfo fromJson(Map<String, dynamic> j) => SnapshotInfo(
        watermark: (j['watermark'] as num?)?.toInt() ?? 0,
        chunks: (j['chunks'] as Map?)?.map((k, v) => MapEntry(k.toString(), (v as num).toInt())) ?? const {},
        rowCount: (j['row_count'] as num?)?.toInt() ?? 0,
      );
}

/// صف جاهز للكتابة في الجدول المحلي كما هو (بيانات مادة، مش عملية).
class SnapshotRows {
  final String table;
  final List<Map<String, dynamic>> rows;
  const SnapshotRows(this.table, this.rows);
}

/// معرّف الـsnapshot الواحد: بيتبدّل كل مرة يتحسب snapshot جديد، فأي جهاز
/// بيقرأ نص snapshot قديم مش هيلخبط نفسه في الجديد.
String snapshotId(int watermark) => 'snap_$watermark';

/// الحالة اللي الجهاز بيسجّلها في `_devices` — الـcompactor بيقراها عشان
/// يعرف أبطأ جهاز نشط.
class DeviceState {
  final String deviceId;
  final int lastHlc;
  final DateTime lastSeen;
  const DeviceState({required this.deviceId, required this.lastHlc, required this.lastSeen});
}

/// إشارة للطبقة إن تصدير/استيراد نسخة احتياطية هي المسار الرسمي للنسخ،
/// لكن الميزة نفسها **مش مبنية** — محتاجة موافقة مينا الأول.
/// المكان محجوز هنا عشان لما تتبني ما نغيّرش تصميم الطبقة.
abstract class BackupExportHook {
  /// مكان التصدير: بياخد صفوف كل الجداول ويطلع ملف.
  Future<List<Map<String, dynamic>>> exportAll();
}
