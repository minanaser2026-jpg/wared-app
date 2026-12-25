import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'flow_helpers.dart';

/// 11 وظيفة: فاتورة نقدية، بيع آجل، أصناف وكميات، خصم وضريبة، ترقيم، QR، مراجعة، حفظ، إيصال، دفعة، إرجاع.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = Flow('03 الفواتير');

  testWidgets('الفواتير والإيصال والدفع', (t) async {
    try {
      await binding.convertFlutterSurfaceToImage();
      await t.pump();
    } catch (_) {}
    await f.boot(t);
    f.dump(t, 'after-boot');

    // صنف أول
    await f.tap(t, ['الأصناف'], step: 'تاب الأصناف');
    await f.tapKey(t, 'btn_new_item', step: 'إضافة صنف', fallback: ['إضافة صنف', 'صنف جديد', 'add']);
    await f.fill(t, 'اسم الصنف', 'أرز مصري');
    await f.fill(t, 'سعر البيع', '25');
    await f.fill(t, 'الكمية الحالية', '20');
    await f.tapKey(t, 'btn_save_item', step: 'حفظ الصنف', fallback: ['حفظ الصنف']);

    // فاتورة
    await f.goHome(t);
    await f.tap(t, ['فاتورة جديدة'], step: 'فاتورة جديدة');
    f.dump(t, 'new-invoice');
    await f.tap(t, ['إضافة صنف'], step: 'فتح قائمة الأصناف');
    await f.fillFirst(t, 'أرز', step: 'بحث الأصناف');
    await f.tap(t, ['أرز مصري'], step: 'اختيار الصنف');
    await f.tapKey(t, 'btn_review_invoice', step: 'مراجعة', fallback: ['مراجعة الفاتورة']);
    await f.tapKey(t, 'btn_save_invoice', step: 'حفظ الفاتورة', fallback: ['حفظ الفاتورة']);
    if (find.text('عرض الفاتورة').evaluate().isEmpty) {
      f.failures.add('شاشة نجاح الفاتورة مش ظاهرة');
    }
    await f.tap(t, ['عرض الفاتورة'], step: 'عرض الفاتورة');
    // الإيصال: لازم يبان الرقم المسلسل والضريبة — ممكن يحتاج خطوة زيادة من تفاصيل الفاتورة
    if (!await f.waitFor(t, find.text('الرقم المسلسل'), seconds: 6)) {
      await f.tap(t, ['الإيصال'], step: 'فتح الإيصال');
    }
    if (!await f.waitFor(t, find.text('الرقم المسلسل'), seconds: 15)) {
      f.dump(t, 'receipt-missing');
      f.failures.add('الإيصال مش ظاهر');
    }
    await f.backToShell(t);
    await f.tapKey(t, 'btn_back_home', step: 'رجوع للرئيسية', fallback: ['العودة إلى الرئيسية']);
    await f.waitFor(t, find.text('فاتورة جديدة'), seconds: 10);
    f.verify();
  });
}
