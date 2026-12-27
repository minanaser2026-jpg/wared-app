import 'package:flutter_test/flutter_test.dart';
import 'package:wared/sync/toast_gate.dart';

void main() {
  test('مزامنة مالقيتش حاجة تعملها: مفيش إشعار خالص', () {
    final g = SyncToastGate();
    expect(g.shouldNotify(0, 0), isFalse);
  });

  test('مزامنة رفعت تعديل واحد: إشعار واحد', () {
    final g = SyncToastGate();
    expect(g.shouldNotify(1, 0), isTrue);
  });

  test('مزامنة نزّلت تعديل واحد: إشعار واحد', () {
    final g = SyncToastGate();
    expect(g.shouldNotify(0, 1), isTrue);
  });

  test('نفس النتيجة ما تتكررش في نفس اللحظة', () {
    final g = SyncToastGate();
    final t0 = DateTime(2026, 12, 27, 13, 0, 0);
    expect(g.shouldNotify(2, 1, now: t0), isTrue);
    expect(g.shouldNotify(2, 1, now: t0.add(const Duration(seconds: 2))), isFalse);
    expect(g.shouldNotify(2, 1, now: t0.add(const Duration(seconds: 30))), isFalse);
  });

  test('بعد ما النتيجة تتغير، إشعار جديد مسموح', () {
    final g = SyncToastGate();
    final t0 = DateTime(2026, 12, 27, 13, 0, 0);
    expect(g.shouldNotify(1, 0, now: t0), isTrue);
    expect(g.shouldNotify(1, 0, now: t0.add(const Duration(seconds: 5))), isFalse);
    expect(g.shouldNotify(2, 0, now: t0.add(const Duration(seconds: 10))), isTrue);
  });

  test('فتح التطبيق تلات مرات من غير أي تعديل: ولا إشعار', () {
    final g = SyncToastGate();
    final t0 = DateTime(2026, 12, 27, 13, 0, 0);
    for (var i = 0; i < 3; i++) {
      expect(g.shouldNotify(0, 0, now: t0.add(Duration(minutes: i))), isFalse);
    }
  });

  test('إضافة صنف ثم مزامنة: إشعار واحد، وبعدها فتح تاني: مفيش', () {
    final g = SyncToastGate();
    final t0 = DateTime(2026, 12, 27, 13, 0, 0);
    expect(g.shouldNotify(0, 0, now: t0), isFalse); // فتح ١
    expect(g.shouldNotify(1, 0, now: t0.add(const Duration(minutes: 1))), isTrue); // الصنف اترفع
    expect(g.shouldNotify(0, 0, now: t0.add(const Duration(minutes: 2))), isFalse); // فتح ٢
    expect(g.shouldNotify(0, 0, now: t0.add(const Duration(minutes: 3))), isFalse); // فتح ٣
  });

  test('نفس النتيجة بعد ما المدة تعدي: مسموح (نتيجة جديدة فعلًا)', () {
    final g = SyncToastGate();
    final t0 = DateTime(2026, 12, 27, 13, 0, 0);
    expect(g.shouldNotify(1, 1, now: t0), isTrue);
    expect(g.shouldNotify(1, 1, now: t0.add(const Duration(minutes: 5))), isTrue);
  });
}
