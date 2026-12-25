import 'dart:math' as math;

/// قرار الضغط (compaction): هل نسمح بمسح عمليات حتى watermark معيّن؟
///
/// القاعدة الذهبية: **مفيش مسح إلا لو كل جهاز نشط شاف العمليات اللي هتتمسح**.
/// الجهاز اللي ما ظهرش خلال النافذة (٣٠ يوم) بيخرج من الحساب، ولما يرجع
/// بيسحب snapshot كامل — فمش بيضيع منه حاجة، بس مش هيشوف تاريخ التغييرات.
class CompactionPlan {
  final int watermark;
  final bool canPrune;
  final String reason;
  final List<String> activeDevices;
  final List<String> staleDevices;

  const CompactionPlan({
    required this.watermark,
    required this.canPrune,
    required this.reason,
    this.activeDevices = const [],
    this.staleDevices = const [],
  });

  @override
  String toString() =>
      'CompactionPlan(watermark=$watermark canPrune=$canPrune reason=$reason '
      'active=${activeDevices.length} stale=${staleDevices.length})';
}

class DeviceCursor {
  final String deviceId;
  final int lastHlc;
  final DateTime lastSeen;
  const DeviceCursor({required this.deviceId, required this.lastHlc, required this.lastSeen});
}

/// يحسب خطة الضغط من حالة الأجهزة.
CompactionPlan planCompaction({
  required int opCount,
  required int maxHlc,
  required List<DeviceCursor> devices,
  required DateTime now,
  int threshold = 2000,
  Duration window = const Duration(days: 30),
}) {
  if (opCount < threshold) {
    return CompactionPlan(
        watermark: 0, canPrune: false, reason: 'عدد العمليات $opCount أقل من الحد $threshold');
  }
  if (maxHlc <= 0) {
    return const CompactionPlan(watermark: 0, canPrune: false, reason: 'مفيش عمليات');
  }

  final active = <DeviceCursor>[];
  final stale = <DeviceCursor>[];
  for (final d in devices) {
    if (now.difference(d.lastSeen) <= window) {
      active.add(d);
    } else {
      stale.add(d);
    }
  }

  if (active.isEmpty) {
    return CompactionPlan(
      watermark: 0,
      canPrune: false,
      reason: 'مفيش جهاز نشط — مش بنمسح من غير شاهد',
      staleDevices: stale.map((e) => e.deviceId).toList(),
    );
  }

  // أبطأ جهاز نشط هو الحد الأعلى الآمن
  final slowest = active.map((e) => e.lastHlc).reduce(math.min);
  final watermark = math.min(slowest, maxHlc);

  if (watermark <= 0) {
    return CompactionPlan(
      watermark: 0,
      canPrune: false,
      reason: 'فيه جهاز نشط لسه ما زامنش أي عملية (last_hlc=0)',
      activeDevices: active.map((e) => e.deviceId).toList(),
      staleDevices: stale.map((e) => e.deviceId).toList(),
    );
  }

  return CompactionPlan(
    watermark: watermark,
    canPrune: true,
    reason: 'كل الأجهزة النشطة (${active.length}) شافت لحد $watermark',
    activeDevices: active.map((e) => e.deviceId).toList(),
    staleDevices: stale.map((e) => e.deviceId).toList(),
  );
}

/// نتيجة محاولة الضغط.
class CompactionResult {
  final bool done;
  final int prunedOps;
  final int watermark;
  final String reason;
  const CompactionResult({
    required this.done,
    this.prunedOps = 0,
    this.watermark = 0,
    this.reason = '',
  });

  @override
  String toString() =>
      'CompactionResult(done=$done pruned=$prunedOps watermark=$watermark reason=$reason)';
}

/// الحد الافتراضي لتشغيل الضغط تلقائيًا (مفيش إعداد للمستخدم).
const int kCompactionThreshold = 2000;

/// نافذة اعتبار الجهاز ميتًا.
const Duration kDeviceWindow = Duration(days: 30);

/// حجم الـchunk في الـsnapshot (حد Firestore ١ ميجا للمستند).
const int kSnapshotChunkSize = 500;
