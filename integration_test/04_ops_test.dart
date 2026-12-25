import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'flow_helpers.dart';

/// 7 وظائف: مصروف، بدء وردية، إغلاق وردية، تقرير مبيعات، تقرير ضريبة، سجل تعديلات، شاشة الاشتراك.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = Flow('04 التشغيل اليومي');

  testWidgets('التشغيل اليومي والتقارير', (t) async {
    try {
      await binding.convertFlutterSurfaceToImage();
      await t.pump();
    } catch (_) {}
    await f.boot(t);
    f.dump(t, 'after-boot');

    // مصروف
    await f.tap(t, ['مصروف'], step: 'تسجيل مصروف');
    await f.fill(t, '0.00', '50');
    await f.tap(t, ['حفظ المصروف'], step: 'حفظ المصروف');

    // تقارير
    await f.tap(t, ['التقارير'], step: 'تاب التقارير');
    f.dump(t, 'reports');
    await f.tap(t, ['ضريبة القيمة المضافة', 'تقرير الضريبة'], step: 'تقرير الضريبة');
    await f.back(t);

    // وردية
    await f.goHome(t);
    await f.tap(t, ['settings'], step: 'الإعدادات');
    await f.tap(t, ['قفل الوردية'], step: 'الوردية');
    await f.tap(t, ['قفل الوردية'], step: 'قفل الوردية');
    await f.back(t);
    // سجل تعديلات
    await f.tap(t, ['سجل التعديلات'], step: 'سجل التعديلات');
    await f.back(t);
    // الاشتراك
    await f.tap(t, ['الاشتراك'], step: 'شاشة الاشتراك');
    f.verify();
  });
}
