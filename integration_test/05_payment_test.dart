import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'flow_helpers.dart';

/// وظائف الدفع والإرجاع: بيع آجل لعميل مسجّل، تسجيل دفعة، إرجاع فاتورة.
/// الخطوات مكتوبة على الشاشات الحالية: طريقة الدفع بتتغيّر من صف «طريقة الدفع»،
/// وصف الفاتورة في القائمة بيبدأ بـ«فاتورة»، وتسجيل الدفعة من شاشة العميل.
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

    // فاتورة آجلة للعميل محمود
    await f.tap(t, ['فاتورة جديدة'], step: 'فاتورة جديدة');
    await f.tap(t, ['إضافة صنف'], step: 'فتح قائمة الأصناف');
    await f.fillFirst(t, 'سكر', step: 'بحث الأصناف');
    await f.tap(t, ['سكر'], step: 'اختيار الصنف');
    await f.tap(t, ['عميل نقدي'], step: 'فتح اختيار العميل');
    f.dump(t, 'customer-picker');
    await f.tap(t, ['محمود'], step: 'اختيار العميل محمود');
    await f.tap(t, ['مراجعة الفاتورة'], step: 'مراجعة');
    await f.tap(t, ['طريقة الدفع'], step: 'فتح طرق الدفع');
    f.dump(t, 'payment-sheet');
    await f.tap(t, ['آجل'], step: 'بيع آجل');
    f.dump(t, 'review-credit');
    await f.tapKey(t, 'btn_save_invoice', step: 'حفظ الفاتورة', fallback: ['حفظ الفاتورة']);
    await f.tap(t, ['عرض الفاتورة'], step: 'عرض الفاتورة');
    await f.back(t);
    await f.tap(t, ['العودة إلى الرئيسية'], step: 'رجوع للرئيسية');

    // الفواتير: الفاتورة لازم تكون ظاهرة في القائمة
    await f.tap(t, ['الفواتير'], step: 'تاب الفواتير');
    // الفاتورة لازم تبان في القائمة: صف «فاتورة <رقم>» ومفيش رسالة «لا فواتير بعد»
    final row = find.textContaining('فاتورة ');
    var seen = false;
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 500));
      if (find.text('لا فواتير بعد').evaluate().isEmpty &&
          row.evaluate().isNotEmpty) {
        seen = true;
        break;
      }
    }
    debugPrint('INVOICE-LIST=${seen ? 'OK' : 'EMPTY'}');
    if (seen) {
      await t.tap(row.first, warnIfMissed: false);
      await f.settle(t);
    }
    f.dump(t, 'invoice-detail');

    // تسجيل دفعة من شاشة العميل (قبل الإرجاع: الإرجاع بيقفل الرصيد فبيتعطّل زر الدفع)
    await f.goHome(t);
    await f.openSettings(t);
    await f.tapKey(t, 'settings_customers', step: 'شاشة العملاء', fallback: ['العملاء']);
    await f.tap(t, ['محمود'], step: 'فتح العميل');
    f.dump(t, 'customer-detail');
    await f.tap(t, ['تسجيل دفعة'], step: 'تسجيل دفعة');
    await f.tapKey(t, 'btn_save_dialog', step: 'حفظ الدفعة', fallback: ['حفظ']);
    f.dump(t, 'after-payment');

    // إرجاع الفاتورة
    await f.goHome(t);
    await f.tap(t, ['الفواتير'], step: 'تاب الفواتير');
    final row2 = find.textContaining('فاتورة ');
    await f.waitFor(t, row2, seconds: 10);
    if (row2.evaluate().isNotEmpty) {
      await t.tap(row2.first, warnIfMissed: false);
      await f.settle(t);
    }
    await f.tap(t, ['إرجاع'], step: 'إرجاع');
    f.dump(t, 'return-sheet');
    await f.tap(t, ['تأكيد الإرجاع'], step: 'تأكيد الإرجاع');
    f.dump(t, 'after-return');

    f.verify();
  });
}
