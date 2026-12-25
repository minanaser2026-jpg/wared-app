import 'models.dart';

/// الواجهة اللي أي مزوّد سحابي لازم ينفّذها (سوبابيز، أو وهمي في الاختبارات).
abstract class SyncRemote {
  /// دفع العمليات. لازم تكون idempotent: نفس الـop_id ما يتطبقش مرتين.
  Future<void> pushOps(List<SyncOp> ops);

  /// سحب العمليات الأحدث من نقطة معينة.
  /// المؤشر مركّب (hlc + op_id) لأن جهازين ممكن يطلعوا نفس الـhlc.
  Future<List<SyncOp>> pullOps(int sinceHlc, String sinceOpId, {int limit = 500});
}

/// remote في الذاكرة: بيحاكي السيرفر بنفس قواعد الـidempotency والترتيب.
/// الهدف إن محرك المزامنة يتختبر كامل بدون نت ولا حساب سحابي.
class InMemoryRemote implements SyncRemote {
  final List<SyncOp> log = [];
  final Set<String> _seen = {};

  /// عدد المحاولات المكررة (لاختبار الـidempotency).
  int duplicateAttempts = 0;

  @override
  Future<void> pushOps(List<SyncOp> ops) async {
    for (final op in ops) {
      if (_seen.contains(op.opId)) {
        duplicateAttempts++;
        continue;
      }
      _seen.add(op.opId);
      log.add(op);
    }
    log.sort((a, b) => a.hlc.compareTo(b.hlc));
  }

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
  Future<void> pushOps(List<SyncOp> ops) async {}

  @override
  Future<List<SyncOp>> pullOps(int sinceHlc, String sinceOpId, {int limit = 500}) async => const [];
}
