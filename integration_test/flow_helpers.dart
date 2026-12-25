import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:wared/main.dart' as app;

/// أدوات مشتركة لكل ملفات الاختبار: تشغيل التطبيق، الضغط على نص، تعبئة حقل، رجوع.
class Flow {
  final String tag;
  final List<String> failures = [];
  Flow(this.tag);

  Future<void> settle(WidgetTester t) async {
    // الأنيميشن متقف على المحاكي، فمش محتاجين نستنى كتير — والوقت هنا بيتحسب من مهلة الاختبار
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  /// يستنى لحد ما عنصر يظهر (بحد أقصى ثواني محددة) بدل ما يفترض إن الشاشة جاهزة.
  Future<bool> waitFor(WidgetTester t, Finder f, {int seconds = 20}) async {
    debugPrint('WAIT> $f');
    for (var i = 0; i < seconds * 5; i++) {
      if (f.evaluate().isNotEmpty) return true;
      await t.pump(const Duration(milliseconds: 200));
    }
    return f.evaluate().isNotEmpty;
  }

  Future<bool> tap(WidgetTester t, List<String> labels, {String? step}) async {
    debugPrint('STEP> ${step ?? labels.first}');
    for (final l in labels) {
      final f = find.text(l);
      if (f.evaluate().isNotEmpty) {
        // آخر تطابق = الشاشة المفتوحة فوق (المسارات الجديدة بتتضاف في الآخر)
        final target = f.evaluate().length > 1 ? f.last : f.first;
        try {
          await t.ensureVisible(target);
          // لازم نستنى التمرير يخلص، وإلا اللمسة تقع على عنصر تاني بعد ما القائمة تتحرك
          for (var i = 0; i < 6; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
        } catch (_) {}
        await t.tap(target, warnIfMissed: false);
        await settle(t);
        return true;
      }
    }
    failures.add('${step ?? ''}: مفيش أي من $labels');
    return false;
  }

  /// ضغط على عنصر بـKey ثابت — مش بيتأثر بتغيّر النصوص أو الأيقونات.
  Future<bool> tapKey(WidgetTester t, String key, {String? step, List<String> fallback = const []}) async {
    debugPrint('STEP> ${step ?? key}');
    final f = find.byKey(Key(key));
    if (f.evaluate().isEmpty) {
      if (fallback.isNotEmpty) {
        debugPrint('KEY> "$key" مش موجود، بجرّب النص');
        return tap(t, fallback, step: step ?? key);
      }
      failures.add('${step ?? ''}: مفتاح "$key" مش موجود');
      return false;
    }
    try {
      await t.ensureVisible(f.first);
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    } catch (_) {}
    await t.tap(f.first, warnIfMissed: false);
    await settle(t);
    return true;
  }

  /// يفتح شاشة الإعدادات من الرئيسية بالـKey.
  Future<void> openSettings(WidgetTester t) async {
    await goHome(t);
    await tapKey(t, 'btn_settings', step: 'أيقونة الإعدادات', fallback: ['settings']);
    await waitFor(t, find.text('حذف الحساب وكل البيانات'), seconds: 10);
  }

  Future<bool> fill(WidgetTester t, String label, String value, {String? step}) async {
    debugPrint('FILL> ${step ?? label}');
    final f = find.widgetWithText(TextField, label);
    if (f.evaluate().isEmpty) {
      failures.add('${step ?? ''}: حقل "$label" مش موجود');
      return false;
    }
    await t.enterText(f.first, value);
    await t.pump(const Duration(milliseconds: 200));
    return true;
  }

  /// يكتب في أول حقل إدخال ظاهر (بيستخدم في حقول البحث المخصصة).
  Future<bool> fillFirst(WidgetTester t, String value, {String? step}) async {
    final f = find.byType(TextField);
    if (f.evaluate().isEmpty) {
      failures.add('${step ?? ''}: مفيش أي حقل إدخال على الشاشة');
      return false;
    }
    await t.enterText(f.first, value);
    await t.pump(const Duration(milliseconds: 250));
    return true;
  }

  Future<void> back(WidgetTester t) async {
    // زرار الرجوع الظاهر في أعلى مسار (آخر واحد في الشجرة) — بيشتغل حتى لو الشاشة بتمنع رجوع النظام
    final keyed = find.byKey(const Key('btn_back'));
    if (keyed.evaluate().isNotEmpty) {
      await t.tap(keyed.last, warnIfMissed: false);
      await settle(t);
      return;
    }
    try {
      await t.pageBack();
      await settle(t);
      return;
    } catch (_) {}
    for (final l in ['chevron_left', 'arrow_forward', 'arrow_back', 'رجوع', 'close']) {
      final f = find.text(l);
      if (f.evaluate().isNotEmpty) {
        await t.tap(f.last, warnIfMissed: false);
        await settle(t);
        return;
      }
    }
  }

  /// تشغيل التطبيق. fresh = يمسح قاعدة البيانات (أول تشغيل حقيقي) ويعمل الأونبوردنج وبيانات المحل.
  Future<void> boot(WidgetTester t, {bool fresh = true, String storeName = 'بقالة النور'}) async {
    if (fresh) {
      try {
        final dir = await getDatabasesPath();
        await deleteDatabase(p.join(dir, 'wared.db'));
      } catch (e) {
        failures.add('مسح قاعدة البيانات: $e');
      }
    }
    app.main();
    await settle(t);
    // الأونبوردنج ٤ صفحات: زرار كل صفحة اسمه 'التالي' ما عدا الأولى والأخيرة 'ابدأ الآن'.
    // نضغط لحد ما نوصل لشاشة بيانات المحل.
    for (var i = 0; i < 10; i++) {
      if (find.widgetWithText(TextField, 'اسم المحل').evaluate().isNotEmpty) {
        dump(t, 'boot-store-setup');
        break;
      }
      final nxt = find.text('التالي');
      if (nxt.evaluate().isNotEmpty) {
        await t.tap(nxt.first, warnIfMissed: false);
        await settle(t);
        continue;
      }
      final start = find.text('ابدأ الآن');
      if (start.evaluate().isNotEmpty) {
        await t.tap(start.first, warnIfMissed: false);
        await settle(t);
        continue;
      }
      await settle(t);
    }
    if (find.widgetWithText(TextField, 'اسم المحل').evaluate().isNotEmpty) {
      dump(t, 'boot-before-fill');
      await fill(t, 'اسم المحل', storeName, step: 'بيانات المحل');
      await fill(t, 'رقم الهاتف', '01000000000');
      await fill(t, 'العنوان', 'شارع الجمهورية، المنيا');
      await tap(t, ['ابدأ', 'حفظ البيانات'], step: 'حفظ بيانات المحل');
      await waitFor(t, find.text('فاتورة جديدة'), seconds: 20);
    }
    debugPrint('KEYS> nav0=${find.byKey(const Key('nav_tab_0')).evaluate().length} '
        'settings=${find.byKey(const Key('btn_settings')).evaluate().length} '
        'back=${find.byKey(const Key('btn_back')).evaluate().length}');
  }

  /// يفضل يرجع لورا لحد ما شريط التنقل السفلي يبان.
  Future<void> backToShell(WidgetTester t) async {
    // لو فيه dialog مفتوح، لازم يتقفل الأول
    if (find.byType(Dialog).evaluate().isNotEmpty || find.byType(AlertDialog).evaluate().isNotEmpty) {
      for (final l in ['إلغاء', 'تم', 'حسنًا', 'موافق', 'close']) {
        final f = find.text(l);
        if (f.evaluate().isNotEmpty) {
          await t.tap(f.first, warnIfMissed: false);
          await settle(t);
          break;
        }
      }
    }
    for (var i = 0; i < 12; i++) {
      if (find.byKey(const Key('nav_tab_0')).evaluate().isNotEmpty) return;
      if (find.text('الرئيسية').evaluate().isNotEmpty) return;
      debugPrint('BACK> محاولة ${i + 1}');
      await back(t);
      await settle(t);
      dump(t, 'back-${i + 1}');
    }
  }

  /// يروح لتاب الرئيسية (شريط التنقل تحت) وبعده أيقونة الإعدادات بتبقى متاحة.
  Future<void> goHome(WidgetTester t) async {
    for (var i = 0; i < 5; i++) {
      if (find.byKey(const Key('btn_settings')).evaluate().isNotEmpty) return; // إحنا في الرئيسية
      if (find.text('الرئيسية').evaluate().isEmpty) await backToShell(t);
      await tapKey(t, 'nav_tab_0', step: 'تاب الرئيسية (محاولة ${i + 1})', fallback: ['الرئيسية']);
      await waitFor(t, find.byKey(const Key('btn_settings')), seconds: 5);
      dump(t, 'after-gohome-${i + 1}');
    }
  }

  /// يطبع كل النصوص الظاهرة على الشاشة — للتشخيص لما خطوة تفشل.
  void dump(WidgetTester t, String where) {
    final texts = <String>[];
    for (final e in find.byType(Text).evaluate()) {
      final w = e.widget as Text;
      if (w.data != null && w.data!.trim().isNotEmpty) texts.add(w.data!.trim());
    }
    debugPrint('SCREEN[$where]: ${texts.take(40).join(' | ')}');
  }

  void verify() {
    if (failures.isNotEmpty) {
      debugPrint('$tag — ${failures.length} خطوة فشلت');
    }
    expect(failures, isEmpty, reason: '$tag — خطوات فشلت:\n${failures.join('\n')}');
  }
}
