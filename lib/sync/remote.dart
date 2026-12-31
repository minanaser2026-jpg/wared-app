import 'models.dart';
import 'snapshot.dart';

/// الواجهة اللي أي مزوّد سحابي لازم ينفّذها (سوبابيز، أو وهمي في الاختبارات).
abstract class SyncRemote {
  /// دفع العمليات. لازم تكون idempotent: نفس الـop_id ما يتطبقش مرتين.
  ///
  /// بترجّع معرّفات العمليات اللي **اتقبلت فعلاً**. ده اللي بيخلي عملية واحدة
  /// مرفوضة (صلاحية أو بيانات) ما توقفش الطابور كله: الباقي بيتعلّم مرفوع،
  /// والمرفوضة تفضل معلّقة لحد ما تتصلح أو تتشال.
  Future<Set<String>> pushOps(List<SyncOp> ops);

  /// سحب العمليات الأحدث من نقطة معينة.
  /// المؤشر مركّب (hlc + op_id) لأن جهازين ممكن يطلعوا نفس الـhlc.
  Future<List<SyncOp>> pullOps(int sinceHlc, String sinceOpId, {int limit = 500});

  /// معلومات الـsnapshot الحالي (لو موجود). لو الجهاز مؤشره أقدم من الـwatermark،
  /// لازم يقرا الـsnapshot الأول — لأن العمليات القديمة اتمسحت.
  Future<SnapshotInfo?> snapshotInfo() async => null;

  /// صفوف الـsnapshot لجدول واحد.
  Future<List<Map<String, dynamic>>> snapshotRows(String table, {required int chunks}) async => const [];

  /// بيسجّل مؤشر الجهاز (بيتنادى بعد كل مزامنة ناجحة) — من غير ده الجهاز
  /// بيتحسب ميت بعد ٣٠ يوم وده اللي بيسمح بالمسح.
  Future<void> touchDevice(int lastHlc) async {}
}

/// remote في الذاكرة: بيحاكي السيرفر بنفس قواعد الـidempotency والترتيب.
/// الهدف إن محرك المزامنة يتختبر كامل بدون نت ولا حساب سحابي.
class InMemoryRemote implements SyncRemote {
  final List<SyncOp> log = [];
  final Set<String> _seen = {};

  /// عدد المحاولات المكررة (لاختبار الـidempotency).
  int duplicateAttempts = 0;

  @override
  Future<Set<String>> pushOps(List<SyncOp> ops) async {
    final accepted = <String>{};
    for (final op in ops) {
      if (_seen.contains(op.opId)) {
        duplicateAttempts++;
        continue;
      }
      _seen.add(op.opId);
      log.add(op);
      accepted.add(op.opId);
    }
    log.sort((a, b) => a.hlc.compareTo(b.hlc));
    return accepted;
  }

  /// snapshot محاكى: watermark + صفوف كل جدول.
  SnapshotInfo? snap;
  final Map<String, List<Map<String, dynamic>>> snapRows = {};

  @override
  Future<SnapshotInfo?> snapshotInfo() async => snap;

  @override
  Future<List<Map<String, dynamic>>> snapshotRows(String table, {required int chunks}) async =>
      snapRows[table] ?? const [];

  @override
  Future<void> touchDevice(int lastHlc) async {}

  @override
  Future<List<SyncOp>> pullOps(int sinceHlc, String sinceOpId, {int limit = 500}) async {
    bool after(SyncOp o) =>
        o.hlc > sinceHlc || (o.hlc == sinceHlc && o.opId.compareTo(sinceOpId) > 0);
    final out = log.where(after).toList()
      ..sort((a, b) {
        final c = a.hlc.compareTo(b.hlc);
        return c != 0 ? c : a.opId.compareTo(b.opId);
      });
    return out.take(limit).toList();
  }
}

/// خطأ السحابة لما المشروع يكون متوقف مؤقتًا (Supabase paused).
class RemotePausedException implements Exception {
  final String message;
  RemotePausedException([this.message = 'الخدمة السحابية موقوفة مؤقتًا']);
  @override
  String toString() => message;
}

/// remote مؤقت لحد ما إعدادات Firebase توصل: مابيرفعش حاجة، والعمليات بتفضل
/// محفوظة في الـoutbox على الجهاز — فمفيش تعديل بيضيع.
class NotConfiguredRemote implements SyncRemote {
  @override
  Future<Set<String>> pushOps(List<SyncOp> ops) async => <String>{};

  @override
  Future<SnapshotInfo?> snapshotInfo() async => null;

  @override
  Future<List<Map<String, dynamic>>> snapshotRows(String table, {required int chunks}) async => const [];

  @override
  Future<void> touchDevice(int lastHlc) async {}

  @override
  Future<List<SyncOp>> pullOps(int sinceHlc, String sinceOpId, {int limit = 500}) async => const [];
}
