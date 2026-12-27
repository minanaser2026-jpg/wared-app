import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:wared/main.dart' as app;
import 'flow_helpers.dart' as fh;

/// إثبات 1.0.10 (33) على محاكي حقيقي — تحريك بالـwidgets مش بالـuiautomator:
///   أ) فاتورة عميل: مفيش اختيار مبدئي، الحفظ مقفول، وبعد «آجل» تتسجل مستحقة.
///   ب) الرئيسية: محصّل / مستحق / متأخر، والضغط على «مستحق» يفتح قائمة الفواتير.
///   ج) صف العميل في القائمة بيقول السبب.
/// كل نقطة بتتصور من الجهاز نفسه (takeScreenshot) والصور بتتحفظ في screenshots/.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = fh.Flow('v33');
  var shot = 0;

  Future<void> snap(WidgetTester t, String name) async {
    shot++;
    final n = 'v33_${shot.toString().padLeft(2, '0')}_$name';
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    try {
      await binding.takeScreenshot(n);
      debugPrint('SNAP> $n');
    } catch (e) {
      f.failures.add('صورة $n: $e');
    }
  }


  /// الحقول في التطبيق بتستخدم hint مش label، فبنكتب بالمكان مش بالاسم.
  Future<bool> fillIdx(WidgetTester t, int i, String value, {String? step}) async {
    final fld = find.byType(TextField);
    if (fld.evaluate().length <= i) {
      f.failures.add('${step ?? ''}: مفيش حقل رقم $i');
      return false;
    }
    await t.enterText(fld.at(i), value);
    await t.pump(const Duration(milliseconds: 200));
    return true;
  }

  testWidgets('التلاتة الجداد في 33', (t) async {
    try {
      await binding.convertFlutterSurfaceToImage();
      await t.pump();
    } catch (_) {}

    // تشغيل نضيف + بيانات المحل (الحقول بالترتيب: الاسم، الهاتف، العنوان)
    try {
      final dir = await getDatabasesPath();
      await deleteDatabase(p.join(dir, 'wared.db'));
    } catch (e) {
      f.failures.add('مسح قاعدة البيانات: $e');
    }
    app.main();
    for (var i = 0; i < 12; i++) {
      if (find.byType(TextField).evaluate().isNotEmpty) break;
      final nxt = find.text('التالي');
      if (nxt.evaluate().isNotEmpty) {
        await t.tap(nxt.first, warnIfMissed: false);
      } else {
        final start = find.text('ابدأ الآن');
        if (start.evaluate().isNotEmpty) await t.tap(start.first, warnIfMissed: false);
      }
      for (var k = 0; k < 6; k++) {
        await t.pump(const Duration(milliseconds: 150));
      }
    }
    f.dump(t, 'after-boot');
    await fillIdx(t, 0, 'بقالة النور', step: 'اسم المحل');
    await fillIdx(t, 1, '01000000000', step: 'الهاتف');
    await fillIdx(t, 2, 'شارع الجمهورية، المنيا', step: 'العنوان');
    await f.tap(t, ['ابدأ', 'حفظ البيانات'], step: 'حفظ بيانات المحل');
    await f.waitFor(t, find.text('فاتورة جديدة'), seconds: 25);
    f.dump(t, 'home-first');

    // ١) صنف
    await f.tap(t, ['الأصناف'], step: 'تاب الأصناف');
    await f.tapKey(t, 'btn_new_item', step: 'إضافة صنف', fallback: ['إضافة صنف', 'صنف جديد']);
    await fillIdx(t, 0, 'أرز مصري', step: 'اسم الصنف');
    await fillIdx(t, 1, '500', step: 'سعر البيع');
    await fillIdx(t, 2, '20', step: 'الكمية');
    await f.tapKey(t, 'btn_save_item', step: 'حفظ الصنف', fallback: ['حفظ الصنف']);

    // ٢) فاتورة جديدة على عميل مسجّل
    await f.goHome(t);
    await f.tap(t, ['فاتورة جديدة'], step: 'فاتورة جديدة');
    f.dump(t, 'new-invoice');
    await f.tap(t, ['إضافة صنف'], step: 'فتح قائمة الأصناف');
    await f.fillFirst(t, 'أرز', step: 'بحث الأصناف');
    await f.tap(t, ['أرز مصري'], step: 'اختيار الصنف');

    // العميل: من صف «عميل نقدي» → «عميل جديد»
    await f.tap(t, ['عميل نقدي', 'اضغط لتغيير العميل أو إضافته'], step: 'فتح اختيار العميل');
    f.dump(t, 'customer-picker');
    await f.tap(t, ['عميل جديد'], step: 'عميل جديد');
    await fillIdx(t, 0, 'أحمد فتحي', step: 'اسم العميل');
    await f.tap(t, ['حفظ العميل'], step: 'حفظ العميل');
    await f.waitFor(t, find.text('أحمد فتحي'), seconds: 15);
    f.dump(t, 'editor-with-customer');

    // ٣) المراجعة: مفيش اختيار مبدئي
    await f.tapKey(t, 'btn_review_invoice', step: 'مراجعة', fallback: ['مراجعة الفاتورة']);
    await f.waitFor(t, find.text('اختر طريقة الدفع أولًا'), seconds: 15);
    final nothingPicked = find.text('اختر طريقة الدفع أولًا').evaluate().isNotEmpty;
    final subtitleBefore = find.text('اختر: مدفوعة الآن أم آجل').evaluate().isNotEmpty;
    final saveDisabled = _isDisabled(t, const Key('btn_save_invoice'));
    debugPrint('CHK> nothing_picked=$nothingPicked subtitle=$subtitleBefore save_disabled=$saveDisabled');
    if (!nothingPicked) f.failures.add('زر الحفظ مش بيقول «اختر طريقة الدفع أولًا» قبل الاختيار');
    if (!subtitleBefore) f.failures.add('صف الدفع مش بيطلب الاختيار قبل ما يختار');
    if (saveDisabled == false) f.failures.add('زر الحفظ مفتوح قبل اختيار طريقة الدفع');
    await snap(t, 'review_nothing_picked');

    // ٤) شيت طرق الدفع
    await f.tap(t, ['اختر: مدفوعة الآن أم آجل', 'طريقة الدفع'], step: 'فتح طرق الدفع');
    await f.waitFor(t, find.text('آجل — غير مدفوعة'), seconds: 10);
    final hasCash = find.text('مدفوعة الآن').evaluate().isNotEmpty;
    final hasCredit = find.text('آجل — غير مدفوعة').evaluate().isNotEmpty;
    debugPrint('CHK> cash=$hasCash credit=$hasCredit');
    if (!hasCash) f.failures.add('اختيار «مدفوعة الآن» مش موجود');
    if (!hasCredit) f.failures.add('اختيار «آجل — غير مدفوعة» مش موجود');
    await snap(t, 'payment_sheet');

    // ٥) اختيار آجل
    await f.tap(t, ['آجل — غير مدفوعة'], step: 'اختيار آجل');
    await f.waitFor(t, find.text('حفظ الفاتورة'), seconds: 10);
    final afterPick = find.text('آجل — غير مدفوعة').evaluate().isNotEmpty;
    final enabled = _isDisabled(t, const Key('btn_save_invoice'));
    debugPrint('CHK> after_credit=$afterPick save_disabled=$enabled');
    if (!afterPick) f.failures.add('بعد اختيار آجل الصف مش بيقول آجل');
    if (enabled != false) f.failures.add('زر الحفظ لسه مقفول بعد اختيار آجل');
    await snap(t, 'review_credit');

    // ٦) الحفظ
    await f.tapKey(t, 'btn_save_invoice', step: 'حفظ الفاتورة', fallback: ['حفظ الفاتورة']);
    await f.waitFor(t, find.text('عرض الفاتورة'), seconds: 20);
    if (find.text('عرض الفاتورة').evaluate().isEmpty) f.failures.add('شاشة نجاح الحفظ مش ظاهرة');
    await snap(t, 'saved');

    // ٧) الرئيسية: التفصيل
    await f.goHome(t);
    await f.waitFor(t, find.text('محصّل'), seconds: 15);
    final hasCollected = find.text('محصّل').evaluate().isNotEmpty;
    final hasDue = find.text('مستحق').evaluate().isNotEmpty;
    final hasOverdue = find.text('متأخر').evaluate().isNotEmpty;
    debugPrint('CHK> collected=$hasCollected due=$hasDue overdue=$hasOverdue');
    if (!hasCollected) f.failures.add('الرئيسية مش بتوري «محصّل»');
    if (!hasDue) f.failures.add('الرئيسية مش بتوري «مستحق»');
    if (!hasOverdue) f.failures.add('الرئيسية مش بتوري «متأخر»');
    await snap(t, 'home_breakdown');

    // ٨) الضغط على «مستحق» يفتح الفواتير
    await f.tap(t, ['مستحق'], step: 'فتح قائمة المستحق');
    await t.pump(const Duration(milliseconds: 800));
    final inList = find.text('أحمد فتحي').evaluate().isNotEmpty ||
        find.text('الفواتير').evaluate().isNotEmpty;
    debugPrint('CHK> list_opened=$inList');
    if (!inList) f.failures.add('الضغط على «مستحق» مش فاتح قائمة الفواتير');
    await snap(t, 'due_list');

    // ٩) صف العميل في قائمة العملاء
    await f.goHome(t);
    await f.tap(t, ['العملاء'], step: 'تاب العملاء');
    await f.waitFor(t, find.text('أحمد فتحي'), seconds: 15);
    final reason = find.textContaining('لم تُحصّل بعد').evaluate().isNotEmpty;
    debugPrint('CHK> customer_reason=$reason');
    if (!reason) f.failures.add('صف العميل مش بيقول سبب الرصيد');
    await snap(t, 'customers_reason');

    f.verify();
  });
}

/// هل الزرار مقفول؟ بنشوف onPressed بتاع الـFilledButton/WBtn.
bool? _isDisabled(WidgetTester t, Key key) {
  final f = find.byKey(key);
  if (f.evaluate().isEmpty) return null;
  final w = f.evaluate().first.widget;
  if (w is ButtonStyleButton) return w.onPressed == null;
  try {
    final inner = find.descendant(of: f, matching: find.byType(ButtonStyleButton));
    if (inner.evaluate().isNotEmpty) {
      final b = inner.evaluate().first.widget as ButtonStyleButton;
      return b.onPressed == null;
    }
  } catch (_) {}
  return null;
}
