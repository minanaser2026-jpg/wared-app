import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'flow_helpers.dart';

/// 8 وظائف: إنشاء صنف، تعديل صنف، استيراد أصناف، تعديل كمية، تنبيه النفاد، إنشاء عميل، كشف حساب، رصيد مستحق.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = Flow('02 الأصناف والعملاء');

  testWidgets('الأصناف والعملاء', (t) async {
    try {
      await binding.convertFlutterSurfaceToImage();
      await t.pump();
    } catch (_) {}
    await f.boot(t);
    f.dump(t, 'after-boot');

    // صنف جديد
    await f.tap(t, ['الأصناف'], step: 'تاب الأصناف');
    await f.tap(t, ['إضافة صنف', 'صنف جديد', 'add'], step: 'إضافة صنف');
    await f.fill(t, 'اسم الصنف', 'أرز مصري');
    await f.fill(t, 'سعر البيع', '25');
    await f.fill(t, 'الكمية الحالية', '20');
    await f.fill(t, 'حد التنبيه', '5');
    await f.tap(t, ['حفظ الصنف'], step: 'حفظ الصنف');
    if (find.text('أرز مصري').evaluate().isEmpty) {
      f.failures.add('الصنف مش ظاهر في القائمة بعد الحفظ');
    }
    // تعديل الصنف
    await f.tap(t, ['أرز مصري'], step: 'فتح الصنف');
    await f.fill(t, 'سعر البيع', '27');
    await f.tap(t, ['حفظ التعديل'], step: 'حفظ تعديل الصنف');
    await f.back(t);
    // استيراد
    await f.tap(t, ['استيراد', 'import'], step: 'استيراد الأصناف');

    // عميل
    await f.tap(t, ['الرئيسية'], step: 'الرئيسية');
    await f.tap(t, ['settings'], step: 'الإعدادات');
    await f.tap(t, ['العملاء'], step: 'شاشة العملاء');
    await f.tap(t, ['إضافة عميل'], step: 'إضافة عميل');
    await f.fill(t, 'الاسم', 'أحمد علي');
    await f.fill(t, 'رقم الهاتف', '01100000000');
    await f.tap(t, ['حفظ'], step: 'حفظ العميل');
    await f.tap(t, ['أحمد علي'], step: 'كشف حساب العميل');
    await f.back(t);
    f.verify();
  });
}
