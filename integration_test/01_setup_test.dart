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
    await f.openSettings(t);
    await f.tapKey(t, 'settings_country', step: 'اختيار الدولة', fallback: ['الدولة والعملة']);
    await f.back(t);
    await f.tapKey(t, 'settings_privacy', step: 'الخصوصية', fallback: ['سياسة الخصوصية']);
    await f.back(t);
    if (find.text('حذف الحساب وكل البيانات').evaluate().isEmpty) {
      await f.openSettings(t);
    }
    await f.tapKey(t, 'settings_delete', step: 'حذف الحساب', fallback: ['حذف الحساب وكل البيانات']);
    f.dump(t, 'after-delete-tap');
    await f.tap(t, ['متابعة'], step: 'متابعة الحذف');
    await f.tap(t, ['حذف نهائي'], step: 'تأكيد الحذف');
    await f.settle(t);
    f.verify();
  });
}
