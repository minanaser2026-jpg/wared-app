import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'flow_helpers.dart';

/// وظائف الدفع والإرجاع: بيع آجل لعميل مسجّل، تسجيل دفعة، إرجاع فاتورة، كشف حساب.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = Flow('05 الدفع والإرجاع');

  testWidgets('الدفع والإرجاع', (t) async {
    try {
      await binding.convertFlutterSurfaceToImage();
      await t.pump();
    } catch (_) {}
    await f.boot(t);

    // صنف
    await f.tap(t, ['الأصناف'], step: 'تاب الأصناف');
    await f.tap(t, ['إضافة صنف', 'add'], step: 'إضافة صنف');
    await f.fill(t, 'اسم الصنف', 'سكر');
    await f.fill(t, 'سعر البيع', '40');
    await f.fill(t, 'الكمية الحالية', '10');
    await f.tap(t, ['حفظ الصنف'], step: 'حفظ الصنف');

    // عميل
    await f.goHome(t);
    await f.openSettings(t);
    await f.tapKey(t, 'settings_customers', step: 'شاشة العملاء', fallback: ['العملاء']);
    await f.waitFor(t, find.text('دفتر العملاء والأرصدة'), seconds: 8);
    await f.tap(t, ['إضافة عميل', 'person_add'], step: 'إضافة عميل');
    await f.fill(t, 'الاسم', 'محمود');
    await f.fill(t, 'رقم الهاتف', '01200000000');
    await f.tap(t, ['حفظ'], step: 'حفظ العميل');
    f.dump(t, 'customers');
    await f.goHome(t);

    // فاتورة آجلة لعميل
    await f.tap(t, ['فاتورة جديدة'], step: 'فاتورة جديدة');
    await f.tap(t, ['إضافة صنف'], step: 'فتح قائمة الأصناف');
    await f.fillFirst(t, 'سكر', step: 'بحث الأصناف');
    await f.tap(t, ['سكر'], step: 'اختيار الصنف');
    await f.tap(t, ['مراجعة الفاتورة'], step: 'مراجعة');
    await f.tap(t, ['آجل'], step: 'بيع آجل');
    f.dump(t, 'review-credit');
    await f.tap(t, ['حفظ الفاتورة'], step: 'حفظ الفاتورة');
    await f.tap(t, ['عرض الفاتورة'], step: 'عرض الفاتورة');
    await f.back(t);
    await f.tap(t, ['العودة إلى الرئيسية'], step: 'رجوع للرئيسية');

    // تفاصيل الفاتورة + دفعة + إرجاع
    await f.tap(t, ['الفواتير'], step: 'تاب الفواتير');
    await f.tap(t, ['سكر'], step: 'فتح الفاتورة');
    f.dump(t, 'invoice-detail');
    await f.tap(t, ['تسجيل دفعة', 'دفعة', 'المدفوع'], step: 'تسجيل دفعة');
    f.dump(t, 'payment-sheet');
    await f.back(t);
    await f.tap(t, ['إرجاع'], step: 'إرجاع');
    f.dump(t, 'return-sheet');
    await f.tap(t, ['تأكيد الإرجاع'], step: 'تأكيد الإرجاع');
    f.verify();
  });
}
