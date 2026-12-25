import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'flow_helpers.dart';

/// 7 وظائف: أول تشغيل، أونبوردنج، بيانات المحل، اختيار الدولة، الإعدادات، الخصوصية، حذف الحساب.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = Flow('01 التهيئة والحساب');

  testWidgets('التهيئة والحساب', (t) async {
    try {
      await binding.convertFlutterSurfaceToImage();
      await t.pump();
    } catch (_) {}
    await f.boot(t);
    f.dump(t, 'after-boot');
    // بيانات المحل اتحفظت → الرئيسية
    if (find.text('فاتورة جديدة').evaluate().isEmpty) {
      f.failures.add('بعد حفظ بيانات المحل مش ظهرت الرئيسية');
    }
    // الإعدادات
    await f.goHome(t);
    await f.tap(t, ['settings'], step: 'أيقونة الإعدادات');
    await f.tap(t, ['الدولة والعملة'], step: 'اختيار الدولة');
    await f.back(t);
    await f.tap(t, ['سياسة الخصوصية'], step: 'الخصوصية');
    await f.back(t);
    if (find.text('حذف الحساب وكل البيانات').evaluate().isEmpty) {
      await f.back(t);
      await f.tap(t, ['settings'], step: 'الإعدادات تاني');
    }
    await f.tap(t, ['حذف الحساب وكل البيانات'], step: 'حذف الحساب');
    f.dump(t, 'after-delete-tap');
    await f.tap(t, ['متابعة'], step: 'متابعة الحذف');
    await f.tap(t, ['حذف نهائي'], step: 'تأكيد الحذف');
    await f.settle(t);
    f.verify();
  });
}
