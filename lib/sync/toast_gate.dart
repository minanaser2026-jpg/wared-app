/// قاعدة الإشعار الصغير بعد المزامنة التلقائية.
///
/// القاعدة اللي طلبها المستخدم بالحرف:
///   - إشعار واحد بس لما المزامنة تكون حرّكت حاجة فعلًا (رفعت أو نزّلت تعديل).
///   - مزامنة في الخلفية مالقيتش حاجة تعملها = صامتة تمامًا، ولا إشعار.
///   - نفس النتيجة ما تتكررش ورا بعضها (مثلًا لو أكتر من مؤشر نادى المزامنة
///     في نفس اللحظة: فتح التطبيق + رجوع الشبكة).
class SyncToastGate {
  /// أقل مدة بين إشعارين لنفس الأرقام — بتمنع التكرار من نداءين متزامنين.
  final Duration sameResultWindow;

  SyncToastGate({this.sameResultWindow = const Duration(seconds: 60)});

  String? _lastSig;
  DateTime? _lastAt;

  /// true = اعرض الإشعار. false = اسكت خالص.
  bool shouldNotify(int pushed, int applied, {DateTime? now}) {
    final moved = pushed + applied;
    if (moved <= 0) return false; // مفيش حاجة اتحركت
    final sig = '$pushed/$applied';
    final t = now ?? DateTime.now();
    final last = _lastAt;
    if (sig == _lastSig && last != null && t.difference(last) < sameResultWindow) {
      return false; // نفس النتيجة لسه معروضة قريب
    }
    _lastSig = sig;
    _lastAt = t;
    return true;
  }

  /// بعد ما المستخدم يشوف النتيجة (أو يفتح شاشة المزامنة) ننسى آخر إشعار.
  void reset() {
    _lastSig = null;
    _lastAt = null;
  }
}
