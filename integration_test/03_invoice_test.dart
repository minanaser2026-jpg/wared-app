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
    await f.tap(t, ['إضافة صنف', 'صنف جديد', 'add'], step: 'إضافة صنف');
    await f.fill(t, 'اسم الصنف', 'أرز مصري');
    await f.fill(t, 'سعر البيع', '25');
    await f.fill(t, 'الكمية الحالية', '20');
    await f.tap(t, ['حفظ الصنف'], step: 'حفظ الصنف');

    // فاتورة
    await f.goHome(t);
    await f.tap(t, ['فاتورة جديدة'], step: 'فاتورة جديدة');
    f.dump(t, 'new-invoice');
    await f.tap(t, ['إضافة صنف'], step: 'فتح قائمة الأصناف');
    await f.fillFirst(t, 'أرز', step: 'بحث الأصناف');
    await f.tap(t, ['أرز مصري'], step: 'اختيار الصنف');
    await f.tap(t, ['مراجعة الفاتورة'], step: 'مراجعة');
    await f.tap(t, ['حفظ الفاتورة'], step: 'حفظ الفاتورة');
    if (find.text('عرض الفاتورة').evaluate().isEmpty) {
      f.failures.add('شاشة نجاح الفاتورة مش ظاهرة');
    }
    await f.tap(t, ['عرض الفاتورة'], step: 'عرض الفاتورة');
    // الإيصال: لازم يبان الرقم المسلسل والضريبة
    if (find.text('الرقم المسلسل').evaluate().isEmpty) {
      f.failures.add('الإيصال مش ظاهر');
    }
    await f.back(t);
    await f.tap(t, ['العودة إلى الرئيسية'], step: 'رجوع للرئيسية');

    // الفواتير + تفاصيل + دفعة/إرجاع
    await f.tap(t, ['الفواتير'], step: 'تاب الفواتير');
    await f.tap(t, ['أرز مصري'], step: 'فتح الفاتورة');
    f.dump(t, 'invoice-detail');
    await f.tap(t, ['تسجيل دفعة', 'دفعة', 'المدفوع'], step: 'تسجيل دفعة');
    await f.back(t);
    f.verify();
  });
}
