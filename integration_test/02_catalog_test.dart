import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'flow_helpers.dart';

/// 8 وظائف: استيراد أصناف، إنشاء صنف، تعديل صنف، تعديل كمية/جرد، تنبيه النفاد،
/// إنشاء عميل، كشف حساب، رصيد مستحق.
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

    // 1) استيراد أصناف من ملف (متاح في الحالة الفاضية)
    await f.tap(t, ['الأصناف'], step: 'تاب الأصناف');
    await f.tap(t, ['استيراد من ملف'], step: 'استيراد الأصناف');
    f.dump(t, 'import-screen');
    await f.back(t);

    // 2) إنشاء صنف
    await f.tapKey(t, 'btn_new_item', step: 'إضافة صنف', fallback: ['إضافة صنف', 'add']);
    await f.fill(t, 'اسم الصنف', 'أرز مصري');
    await f.fill(t, 'سعر البيع', '25');
    await f.fill(t, 'الكمية الحالية', '20');
    await f.fill(t, 'حد التنبيه', '5');
    await f.tapKey(t, 'btn_save_item', step: 'حفظ الصنف', fallback: ['حفظ الصنف']);
    if (!await f.waitFor(t, find.text('أرز مصري'), seconds: 15)) {
      f.failures.add('الصنف مش ظاهر في القائمة بعد الحفظ');
    }

    // 3) تعديل الصنف من شاشة التفاصيل
    await f.tap(t, ['أرز مصري'], step: 'فتح الصنف');
    f.dump(t, 'item-detail');
    await f.tap(t, ['edit'], step: 'تعديل الصنف');
    await f.fill(t, 'سعر البيع', '27');
    await f.tapKey(t, 'btn_save_item', step: 'حفظ تعديل الصنف', fallback: ['حفظ التعديل']);

    // 4) تعديل كمية/جرد من التفاصيل
    if (find.text('إضافة كمية للمخزون').evaluate().isEmpty) await f.back(t);
    await f.tap(t, ['إضافة كمية للمخزون'], step: 'إضافة كمية للمخزون');
    await f.back(t);   // يقفل شيت إضافة الكمية
    await f.back(t);   // يرجع من تفاصيل الصنف
    await f.backToShell(t);
    f.dump(t, 'after-item-flow');

    // 5) عميل
    await f.openSettings(t);
    await f.tapKey(t, 'settings_customers', step: 'شاشة العملاء', fallback: ['العملاء']);
    await f.tap(t, ['إضافة عميل'], step: 'إضافة عميل');
    await f.fill(t, 'الاسم', 'أحمد علي');
    await f.fill(t, 'رقم الهاتف', '01100000000');
    await f.tapKey(t, 'btn_save_dialog', step: 'حفظ العميل', fallback: ['حفظ']);
    if (!await f.waitFor(t, find.text('أحمد علي'), seconds: 15)) {
      f.failures.add('العميل مش ظاهر في القائمة بعد الحفظ');
    }
    await f.tap(t, ['أحمد علي'], step: 'كشف حساب العميل');
    f.dump(t, 'customer-detail');
    await f.backToShell(t);
    f.verify();
  });
}
