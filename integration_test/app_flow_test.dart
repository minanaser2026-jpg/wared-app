
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:wared/main.dart' as app;

/// اختبار الوظائف الكامل على محاكي/جهاز حقيقي.
/// كل خطوة بتصور الشاشة، وأي خطوة فاشلة بتتجمّع في الآخر عشان نعرف كل النواقص مرة واحدة.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final failures = <String>[];
  var shot = 0;
  var mode = 'day';

  Future<void> snap(WidgetTester t, String name) async {
    shot++;
    final n = '${shot.toString().padLeft(2, '0')}_${mode}_$name';
    try {
      await binding.takeScreenshot(n);
    } catch (e) {
      failures.add('screenshot $n: $e');
    }
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<bool> tapText(WidgetTester t, List<String> labels, {String? step}) async {
    for (final l in labels) {
      final f = find.text(l);
      if (f.evaluate().isNotEmpty) {
        await t.tap(f.first, warnIfMissed: false);
        await settle(t);
        return true;
      }
    }
    failures.add('${step ?? ''}: مفيش أي من $labels');
    return false;
  }

  Future<bool> fill(WidgetTester t, String label, String value, {String? step}) async {
    final f = find.widgetWithText(TextField, label);
    if (f.evaluate().isEmpty) {
      failures.add('${step ?? ''}: حقل "$label" مش موجود');
      return false;
    }
    await t.enterText(f.first, value);
    await t.pump(const Duration(milliseconds: 200));
    return true;
  }

  Future<void> back(WidgetTester t) async {
    try {
      await t.pageBack();
      await settle(t);
      return;
    } catch (_) {}
    final f = find.text('رجوع');
    if (f.evaluate().isNotEmpty) {
      await t.tap(f.first, warnIfMissed: false);
    } else {
      final b = find.text('arrow_back');
      if (b.evaluate().isNotEmpty) await t.tap(b.first, warnIfMissed: false);
    }
    await settle(t);
  }

  setUpAll(() async {
    // أول تشغيل حقيقي: نمسح قاعدة البيانات
    try {
      final dir = await getDatabasesPath();
      await deleteDatabase(p.join(dir, 'wared.db'));
    } catch (e) {
      failures.add('مسح قاعدة البيانات: $e');
    }
  });

  testWidgets('الرحلة الكاملة: تهيئة → بيانات المحل → صنف → عميل → فاتورة → إيصال → دفعة → مصروف → وردية → ضريبة → سجل → الوضع الليلي → حذف الحساب',
      (tester) async {
    try {
      await binding.convertFlutterSurfaceToImage();
      await tester.pump();
    } catch (_) {}

    app.main();
    await settle(tester);
    await snap(tester, 'launch');

    // 1) أول تشغيل + أونبوردنج
    for (var i = 0; i < 4; i++) {
      if (find.text('التالي').evaluate().isNotEmpty) {
        await tester.tap(find.text('التالي').first, warnIfMissed: false);
        await settle(tester);
      }
    }
    await snap(tester, 'onboarding');
    await tapText(tester, ['ابدأ الآن', 'تخطي'], step: 'أونبوردنج');
    await snap(tester, 'store_setup');

    // 2) بيانات المحل
    await fill(tester, 'اسم المحل', 'بقالة النور', step: 'بيانات المحل');
    await fill(tester, 'رقم الهاتف', '01000000000');
    await fill(tester, 'العنوان', 'شارع الجمهورية، المنيا');
    await snap(tester, 'store_filled');
    await tapText(tester, ['حفظ البيانات', 'ابدأ'], step: 'حفظ بيانات المحل');
    await settle(tester);
    await snap(tester, 'home');

    // 3) صنف
    await tapText(tester, ['الأصناف'], step: 'تاب الأصناف');
    await snap(tester, 'items_empty');
    await tapText(tester, ['إضافة صنف', 'صنف جديد', 'add'], step: 'إضافة صنف');
    await fill(tester, 'اسم الصنف', 'أرز مصري');
    await fill(tester, 'سعر البيع', '25');
    await fill(tester, 'الكمية الحالية', '20');
    await fill(tester, 'حد التنبيه', '5');
    await snap(tester, 'new_item');
    await tapText(tester, ['حفظ الصنف'], step: 'حفظ الصنف');
    await settle(tester);
    await snap(tester, 'items_list');

    // 4) عميل
    await tapText(tester, ['الرئيسية'], step: 'الرئيسية');
    await tapText(tester, ['settings'], step: 'أيقونة الإعدادات');
    await snap(tester, 'settings');
    await tapText(tester, ['العملاء'], step: 'شاشة العملاء');
    await snap(tester, 'customers_empty');
    await tapText(tester, ['إضافة عميل'], step: 'إضافة عميل');
    await fill(tester, 'الاسم', 'أحمد علي');
    await fill(tester, 'رقم الهاتف', '01100000000');
    await tapText(tester, ['حفظ'], step: 'حفظ العميل');
    await settle(tester);
    await snap(tester, 'customers_list');
    await back(tester);

    // 5) فاتورة
    await back(tester);
    await tapText(tester, ['فاتورة جديدة'], step: 'فاتورة جديدة');
    await snap(tester, 'new_invoice');
    await fill(tester, 'ابحث بالاسم أو الباركود', 'أرز');
    await settle(tester);
    await tapText(tester, ['أرز مصري'], step: 'اختيار الصنف');
    await snap(tester, 'invoice_with_item');
    await tapText(tester, ['مراجعة الفاتورة'], step: 'مراجعة');
    await snap(tester, 'review');
    await tapText(tester, ['حفظ الفاتورة'], step: 'حفظ الفاتورة');
    await settle(tester);
    await snap(tester, 'invoice_saved');
    await tapText(tester, ['عرض الفاتورة'], step: 'عرض الفاتورة');
    await snap(tester, 'receipt');
    await back(tester);
    await tapText(tester, ['العودة إلى الرئيسية'], step: 'رجوع للرئيسية');
    await snap(tester, 'home_after_invoice');

    // 6) مصروف
    await tapText(tester, ['مصروف'], step: 'تسجيل مصروف');
    await snap(tester, 'expense_sheet');
    await fill(tester, '0.00', '50');
    await tapText(tester, ['حفظ المصروف'], step: 'حفظ المصروف');
    await settle(tester);
    await snap(tester, 'home_after_expense');

    // 7) الفواتير والتقارير
    await tapText(tester, ['الفواتير'], step: 'تاب الفواتير');
    await snap(tester, 'invoices_list');
    await tapText(tester, ['التقارير'], step: 'تاب التقارير');
    await snap(tester, 'reports');

    // 8) الوردية + تقرير الضريبة + السجل
    await tapText(tester, ['الرئيسية'], step: 'الرئيسية');
    await tapText(tester, ['settings'], step: 'الإعدادات');
    await tapText(tester, ['قفل الوردية'], step: 'الوردية');
    await snap(tester, 'shift');
    await back(tester);
    await tapText(tester, ['تقرير الضريبة'], step: 'تقرير الضريبة');
    await snap(tester, 'tax_report');
    await back(tester);
    await tapText(tester, ['سجل التعديلات'], step: 'سجل التعديلات');
    await snap(tester, 'audit');
    await back(tester);

    // 9) الوضع الليلي
    mode = 'night';
    await tapText(tester, ['الوضع الليلي'], step: 'الوضع الليلي');
    await tapText(tester, ['داكن دائمًا', 'داكن'], step: 'اختيار داكن');
    await snap(tester, 'settings_night');
    await back(tester);
    await snap(tester, 'home_night');
    await tapText(tester, ['الفواتير'], step: 'الفواتير ليل');
    await snap(tester, 'invoices_night');
    await tapText(tester, ['الأصناف'], step: 'الأصناف ليل');
    await snap(tester, 'items_night');
    await tapText(tester, ['التقارير'], step: 'التقارير ليل');
    await snap(tester, 'reports_night');

    // 10) الخصوصية وحذف الحساب
    await tapText(tester, ['الرئيسية'], step: 'الرئيسية');
    await tapText(tester, ['settings'], step: 'الإعدادات');
    await tapText(tester, ['سياسة الخصوصية'], step: 'الخصوصية');
    await snap(tester, 'privacy');
    await back(tester);
    await tapText(tester, ['حذف نهائي', 'حذف الحساب'], step: 'حذف الحساب');
    await snap(tester, 'delete_confirm');
    await tapText(tester, ['تأكيد أخير', 'حذف نهائي', 'متابعة'], step: 'تأكيد الحذف');
    await settle(tester);
    await snap(tester, 'after_delete');

    expect(failures, isEmpty, reason: 'خطوات فشلت:\n${failures.join('\n')}');
  });
}
