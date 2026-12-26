import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:wared/app.dart';

/// جولة صور: تمشي على كل الأقسام وتاخد screenshot لكل شاشة، نهاري وليلي.
/// مفيش أي assert على المحتوى — أي خطوة تفشل تتسجّل وتكمّل الجولة.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final skipped = <String>[];
  var n = 0;
  var mode = 'day';

  final shotKey = GlobalKey();

  /// بيصوّر الشجرة كلها من RepaintBoundary وبيكتب PNG على مساحة التطبيق،
  /// وبعدين السكربت بيسحبها بـ adb run-as.
  /// صورة من داخل التطبيق. بتشتغل على كل الشاشات ما عدا الرئيسية: تصويرها
  /// من جوّه التطبيق بيوقّع العملية على المحاكي (مشكلة في شجرة الرسم نفسها).
  Future<void> shot(WidgetTester t, String name) async {
    n++;
    final id = '${n.toString().padLeft(2, '0')}_${name}_$mode';
    debugPrint('SHOT> $id');
    try {
      final boundary = shotKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        debugPrint('SHOT-FAIL> $id: مفيش RepaintBoundary');
        return;
      }
      final image = await boundary.toImage(pixelRatio: 0.55);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final dir = Directory('${await getDatabasesPath()}/../files/shots');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      File('${dir.path}/$id.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      debugPrint('SHOT-OK> $id');
    } catch (e) {
      debugPrint('SHOT-FAIL> $id: $e');
    }
    await t.pump(const Duration(milliseconds: 50));
  }

  /// للشاشة اللي بتوقّع التطبيق: بنعلّم في اللوج ونسيبها ظاهرة، والسكربت
  /// برّه بيصوّر الجهاز ويسمّي الصور بالترتيب.
  Future<void> shotDevice(WidgetTester t, String name) async {
    n++;
    final id = '${n.toString().padLeft(2, '0')}_${name}_$mode';
    debugPrint('DEVICE> $id');
    final end = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 150));
    }
    debugPrint('DEVICE-END> $id');
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 180));
    }
  }

  /// يضغط على أول نص متاح، بعد ما يتأكد إنه ظاهر (ensureVisible) وبعد ما التمرير يهدى.
  Future<bool> tap(WidgetTester t, List<String> labels, {String? what}) async {
    for (final l in labels) {
      final f = find.text(l);
      if (f.evaluate().isEmpty) continue;
      try {
        await t.ensureVisible(f.last);
      } catch (_) {}
      await settle(t);
      try {
        await t.tap(f.last, warnIfMissed: false);
      } catch (_) {
        continue;
      }
      await settle(t);
      return true;
    }
    debugPrint('SKIP> ${what ?? labels.first} — مفيش أي من $labels');
    skipped.add(what ?? labels.first);
    return false;
  }

  Future<bool> fill(WidgetTester t, String label, String value, {String? what}) async {
    final f = find.widgetWithText(TextField, label);
    if (f.evaluate().isEmpty) {
      debugPrint('SKIP> حقل $label مش موجود (${what ?? ''})');
      skipped.add('حقل $label');
      return false;
    }
    try {
      await t.ensureVisible(f.last);
    } catch (_) {}
    await t.enterText(f.last, value);
    await settle(t);
    return true;
  }

  Future<bool> fillFirst(WidgetTester t, String value) async {
    final f = find.byType(TextField);
    if (f.evaluate().isEmpty) return false;
    await t.enterText(f.first, value);
    await settle(t);
    return true;
  }

  Future<void> back(WidgetTester t) async {
    for (final l in ['chevron_left', 'arrow_forward', 'arrow_back', 'رجوع', 'close']) {
      final f = find.text(l);
      if (f.evaluate().isNotEmpty) {
        await t.tap(f.last, warnIfMissed: false);
        await settle(t);
        return;
      }
    }
    try {
      await t.pageBack();
      await settle(t);
    } catch (_) {}
  }

  Future<void> toShell(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      if (find.text('الرئيسية').evaluate().isNotEmpty) return;
      await back(t);
    }
  }

  Future<void> tab(WidgetTester t, String label) async {
    await toShell(t);
    await tap(t, [label], what: 'تاب $label');
  }

  testWidgets('جولة صور لكل الشاشات', (t) async {
    try {
      await binding.convertFlutterSurfaceToImage();
      await t.pump();
    } catch (_) {}

    // أول تشغيل
    try {
      final dir = await getDatabasesPath();
      await deleteDatabase(p.join(dir, 'wared.db'));
    } catch (_) {}
    final state = AppState();
    await state.init();
    await t.pumpWidget(RepaintBoundary(key: shotKey, child: WaredApp(state: state)));
    await settle(t);

    // ١) الأونبوردنج — أربع صفحات
    for (var page = 1; page <= 4; page++) {
      await shot(t, 'onboarding_$page');
      if (page < 4) {
        await tap(t, ['التالي', 'ابدأ الآن'], what: 'صفحة $page');
      }
    }
    await tap(t, ['ابدأ الآن'], what: 'أونبوردنج');
    await settle(t);

    // ٢) بيانات المحل
    await shot(t, 'store_setup');
    await fill(t, 'اسم المحل', 'بقالة النور');
    await fill(t, 'رقم الهاتف', '01000000000');
    await fill(t, 'العنوان', 'شارع الجمهورية، المنيا');
    await shot(t, 'store_setup_filled');
    await tap(t, ['ابدأ', 'حفظ البيانات'], what: 'حفظ بيانات المحل');
    for (var i = 0; i < 20; i++) {
      if (find.text('فاتورة جديدة').evaluate().isNotEmpty) break;
      await settle(t);
    }

    // ٣) حالات فاضية
    await shotDevice(t, 'home_empty');
    await tab(t, 'الفواتير');
    await shot(t, 'invoices_empty');
    await tab(t, 'الأصناف');
    await shot(t, 'items_empty');
    await tab(t, 'التقارير');
    await shot(t, 'reports_empty');

    // ٤) استيراد الأصناف (من الحالة الفاضية)
    await tab(t, 'الأصناف');
    await tap(t, ['استيراد من ملف'], what: 'استيراد الأصناف');
    await shot(t, 'import_items');
    await back(t);

    // ٥) صنف جديد
    await tap(t, ['إضافة صنف', 'add'], what: 'إضافة صنف');
    await shot(t, 'new_item');
    await fill(t, 'اسم الصنف', 'أرز مصري');
    await fill(t, 'سعر البيع', '25');
    await fill(t, 'الكمية الحالية', '20');
    await fill(t, 'حد التنبيه', '5');
    await shot(t, 'new_item_filled');
    await tap(t, ['حفظ الصنف'], what: 'حفظ الصنف');
    await shot(t, 'items_list');

    // ٦) تفاصيل الصنف وحركة الصنف
    await tap(t, ['أرز مصري'], what: 'تفاصيل الصنف');
    await shot(t, 'item_detail');
    await back(t);

    // ٧) عميل
    await tab(t, 'الرئيسية');
    await tap(t, ['settings'], what: 'الإعدادات');
    await shot(t, 'settings');
    await tap(t, ['العملاء'], what: 'العملاء');
    await shot(t, 'customers_empty');
    await tap(t, ['إضافة عميل'], what: 'إضافة عميل');
    await fill(t, 'الاسم', 'أحمد علي');
    await fill(t, 'رقم الهاتف', '01100000000');
    await tap(t, ['حفظ'], what: 'حفظ العميل');
    await shot(t, 'customers_list');
    await tap(t, ['أحمد علي'], what: 'تفاصيل العميل');
    await shot(t, 'customer_detail');
    await back(t);

    // ٨) الإعدادات والباقي من القوائم
    await back(t);
    await tap(t, ['settings'], what: 'الإعدادات');
    await tap(t, ['الموظفون والصلاحيات'], what: 'الموظفين');
    await shot(t, 'employees');
    await back(t);
    await tap(t, ['سجل التعديلات'], what: 'سجل التعديلات');
    await shot(t, 'audit');
    await back(t);
    await tap(t, ['الاشتراك'], what: 'الاشتراك');
    await shot(t, 'subscription');
    await back(t);
    await tap(t, ['سياسة الخصوصية'], what: 'الخصوصية');
    await shot(t, 'privacy');
    await back(t);
    await tap(t, ['قفل الوردية'], what: 'الوردية');
    await shot(t, 'shift');
    await back(t);
    await back(t);

    // ٩) فاتورة كاملة
    await tab(t, 'الرئيسية');
    await tap(t, ['فاتورة جديدة'], what: 'فاتورة جديدة');
    await shot(t, 'new_invoice');
    await tap(t, ['إضافة صنف'], what: 'شيت إضافة صنف');
    await shot(t, 'add_item_sheet');
    await fillFirst(t, 'أرز');
    await tap(t, ['أرز مصري'], what: 'اختيار الصنف');
    await shot(t, 'invoice_with_item');
    await tap(t, ['مراجعة الفاتورة'], what: 'المراجعة');
    await shot(t, 'review_invoice');
    await tap(t, ['حفظ الفاتورة'], what: 'حفظ الفاتورة');
    await shot(t, 'invoice_saved');
    await tap(t, ['عرض الفاتورة'], what: 'عرض الفاتورة');
    await shot(t, 'receipt');
    // في نسخة الفحص فقط: نحفظ أوامر الطابعة الحقيقية (٥٨ و٨٠ مم) عشان نراجعها
    if (find.byKey(const Key('btn_dump_escpos')).evaluate().isNotEmpty) {
      await t.tap(find.byKey(const Key('btn_dump_escpos')), warnIfMissed: false);
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await shot(t, 'receipt_dumped');
    }
    await back(t);
    await tap(t, ['العودة إلى الرئيسية'], what: 'رجوع للرئيسية');

    // ١٠) تفاصيل الفاتورة من القائمة
    await tab(t, 'الفواتير');
    await shot(t, 'invoices_list');
    await tap(t, ['أرز مصري'], what: 'تفاصيل الفاتورة');
    await shot(t, 'invoice_detail');
    await back(t);

    // ١١) مصروف
    await tab(t, 'الرئيسية');
    await tap(t, ['مصروف'], what: 'شيت المصروف');
    await shot(t, 'expense_sheet');
    await fillFirst(t, '50');
    await tap(t, ['حفظ المصروف'], what: 'حفظ المصروف');

    // ١٢) التقارير وتقرير الضريبة
    await tab(t, 'التقارير');
    await shot(t, 'reports');
    await tap(t, ['ضريبة القيمة المضافة', 'تقرير الضريبة'], what: 'تقرير الضريبة');
    await shot(t, 'tax_report');
    await back(t);

    // ١٢ب) عن التطبيق والصفحات القانونية والمزامنة (شاشات أساسية في المعرض)
    await tab(t, 'الرئيسية');
    await tap(t, ['settings'], what: 'الإعدادات');
    await tap(t, ['عن التطبيق'], what: 'عن التطبيق');
    await shot(t, 'about');
    await back(t);
    await tap(t, ['شروط الاستخدام'], what: 'شروط الاستخدام');
    await shot(t, 'terms');
    await back(t);
    await tap(t, ['الدعم والمساعدة'], what: 'الدعم والمساعدة');
    await shot(t, 'support');
    await back(t);
    await tap(t, ['المزامنة السحابية'], what: 'المزامنة');
    await shot(t, 'sync_signin');
    await tap(t, ['إنشاء حساب', 'حساب جديد'], what: 'إنشاء حساب');
    await shot(t, 'create_account');
    await back(t);
    await back(t);

    // ١٢ج) مسار الرجوع: نفتح شاشة ونرجع، ونتأكد إننا رجعنا للرئيسية
    await tab(t, 'الرئيسية');
    await tap(t, ['settings'], what: 'الإعدادات (مسار الرجوع)');
    await shot(t, 'back_settings_in');
    await back(t);
    await settle(t);
    if (find.text('فاتورة جديدة').evaluate().isEmpty) {
      skipped.add('الرجوع من الإعدادات مرجّعش للرئيسية');
    }
    await shot(t, 'back_settings_out');

    await tap(t, ['settings'], what: 'الإعدادات');
    await tap(t, ['العملاء'], what: 'العملاء (مسار الرجوع)');
    await shot(t, 'back_customers_in');
    await back(t);
    await settle(t);
    await back(t);
    await settle(t);
    if (find.text('فاتورة جديدة').evaluate().isEmpty) {
      skipped.add('الرجوع من العملاء مرجّعش للرئيسية');
    }
    await shot(t, 'back_customers_out');

    // ١٣) الوضع الليلي — نعيد أهم الشاشات
    mode = 'night';
    await tab(t, 'الرئيسية');
    await tap(t, ['settings'], what: 'الإعدادات (ليلي)');
    await tap(t, ['الوضع الليلي'], what: 'الوضع الليلي');
    await tap(t, ['داكن دائمًا', 'داكن'], what: 'اختيار داكن');
    await shot(t, 'settings');
    await back(t);
    await shotDevice(t, 'home');
    await tab(t, 'الفواتير');
    await shot(t, 'invoices');
    await tab(t, 'الأصناف');
    await shot(t, 'items');
    await tab(t, 'التقارير');
    await shot(t, 'reports');

    debugPrint('TOUR-DONE> shots=$n skipped=${skipped.length}');
    for (final s in skipped) {
      debugPrint('SKIPPED> $s');
    }
  });
}
