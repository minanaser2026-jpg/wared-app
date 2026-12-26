// صور شاشات «عن التطبيق» و«الاشتراك» من التطبيق نفسه على محاكي حقيقي.
// الصور بتتاخد من داخل التطبيق (RepaintBoundary) زي جولة الصور، لأن تصوير
// الجهاز من برّه على المحاكي البطيء بيرجّع إطارات قديمة أو سوداء.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:wared/app.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final shotKey = GlobalKey();
  var n = 0;
  final problems = <String>[];

  Future<void> shot(WidgetTester t, String name) async {
    n++;
    final id = '${n.toString().padLeft(2, '0')}_$name';
    try {
      final boundary = shotKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        problems.add('$id: مفيش RepaintBoundary');
        return;
      }
      final image = await boundary.toImage(pixelRatio: 0.9);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final dir = Directory('${await getDatabasesPath()}/../files/shots');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      File('${dir.path}/$id.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      debugPrint('SHOT-OK> $id');
    } catch (e) {
      problems.add('$id: $e');
    }
    await t.pump(const Duration(milliseconds: 50));
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 180));
    }
  }

  Future<bool> tap(WidgetTester t, List<String> labels, {String? what}) async {
    for (final l in labels) {
      final f = find.text(l);
      if (f.evaluate().isEmpty) continue;
      try {
        await t.ensureVisible(f.last);
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
      } catch (_) {}
      await t.tap(f.last, warnIfMissed: false);
      await settle(t);
      return true;
    }
    problems.add('${what ?? labels.first}: مفيش أي من $labels');
    return false;
  }

  Future<bool> tapKey(WidgetTester t, String key, {String? what, List<String> fallback = const []}) async {
    final f = find.byKey(Key(key));
    if (f.evaluate().isEmpty) {
      if (fallback.isNotEmpty) return tap(t, fallback, what: what);
      problems.add('${what ?? key}: مفتاح "$key" مش موجود');
      return false;
    }
    try {
      await t.ensureVisible(f.first);
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    } catch (_) {}
    await t.tap(f.first, warnIfMissed: false);
    await settle(t);
    return true;
  }

  Future<bool> fill(WidgetTester t, String label, String value) async {
    final f = find.widgetWithText(TextField, label);
    if (f.evaluate().isEmpty) {
      problems.add('حقل "$label" مش موجود');
      return false;
    }
    await t.enterText(f.first, value);
    await t.pump(const Duration(milliseconds: 200));
    return true;
  }

  Future<void> back(WidgetTester t) async {
    try {
      final ctx = t.element(find.byType(Scaffold).first);
      final nav = Navigator.of(ctx);
      if (nav.canPop()) {
        nav.pop();
        await settle(t);
        return;
      }
    } catch (_) {}
    try {
      await t.pageBack();
      await settle(t);
    } catch (_) {}
  }

  /// أول تشغيل كامل: قاعدة بيانات جديدة، تعريف، بيانات المحل، الرئيسية.
  /// وبيتصوّر خطوة بخطوة، لأن ده أول تشغيل حقيقي اللي بيشوفه المستخدم.
  Future<void> boot(WidgetTester t, {bool capture = false}) async {
    try {
      final dir = await getDatabasesPath();
      await deleteDatabase(p.join(dir, 'wared.db'));
    } catch (_) {}
    final state = AppState();
    await state.init();
    await t.pumpWidget(RepaintBoundary(key: shotKey, child: WaredApp(state: state)));
    await settle(t);

    // شاشة التعريف — أربع صفحات (الصور اختيارية: جولة المعرض هي اللي بتصوّرها)
    if (capture) await shot(t, 'onboarding_1');
    for (var page = 2; page <= 4; page++) {
      await tap(t, ['التالي', 'ابدأ الآن'], what: 'صفحة ${page - 1}');
      if (capture) await shot(t, 'onboarding_$page');
    }
    await tap(t, ['ابدأ الآن'], what: 'أونبوردنج');
    await settle(t);

    // بيانات المحل — فاضية، وبعد الكتابة
    if (capture) await shot(t, 'store_setup');
    await fill(t, 'اسم المحل', 'بقالة النور');
    await fill(t, 'رقم الهاتف', '01000000000');
    await fill(t, 'العنوان', 'شارع الجمهورية، المنيا');
    await settle(t);
    if (capture) await shot(t, 'store_setup_filled');
    await tap(t, ['ابدأ', 'حفظ البيانات'], what: 'حفظ بيانات المحل');
    for (var i = 0; i < 25; i++) {
      if (find.text('فاتورة جديدة').evaluate().isNotEmpty) break;
      await settle(t);
    }
    await settle(t);
    if (capture) await shot(t, 'home_first_run');
    if (find.text('فاتورة جديدة').evaluate().isEmpty) problems.add('الرئيسية مفتحتش بعد بيانات المحل');
  }

  Future<void> openSettings(WidgetTester t) async {
    await tapKey(t, 'btn_settings', what: 'أيقونة الإعدادات', fallback: ['settings']);
    final ok = find.text('حذف الحساب وكل البيانات').evaluate().isNotEmpty ||
        find.text('عن التطبيق').evaluate().isNotEmpty;
    if (!ok) problems.add('شاشة الإعدادات مفتحتش');
  }

  /// آخر صفوف الإعدادات (عن التطبيق والاشتراك) تحت شريط التنقل، فلازم القائمة
  /// تنزل لآخرها قبل الضغط، وإلا اللمسة تقع على الشريط.
  Future<void> scrollSettingsToEnd(WidgetTester t) async {
    final list = find.byType(Scrollable);
    if (list.evaluate().isEmpty) return;
    for (var i = 0; i < 4; i++) {
      await t.drag(list.last, const Offset(0, -500));
      await t.pump(const Duration(milliseconds: 250));
    }
    await settle(t);
  }

  testWidgets('شاشات عن التطبيق والاشتراك والصفحات القانونية', (t) async {
    try {
      await binding.convertFlutterSurfaceToImage();
      await t.pump();
    } catch (_) {}
    await boot(t);
    await openSettings(t);

    // ١) عن التطبيق — فوق وتحت
    await scrollSettingsToEnd(t);
    await tapKey(t, 'settings_about', what: 'فتح عن التطبيق');
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 200));
      if (find.text('ما الجديد').evaluate().isNotEmpty) break;
    }
    if (find.text('ما الجديد').evaluate().isEmpty) problems.add('شاشة عن التطبيق مفتحتش');
    await settle(t);
    await shot(t, 'about_top');
    final sc = find.byType(Scrollable);
    if (sc.evaluate().isNotEmpty) {
      await t.drag(sc.last, const Offset(0, -600));
      await settle(t);
    }
    await shot(t, 'about_bottom');
    await back(t);
    await settle(t);

    // ١ب) الصفحات القانونية من داخل «عن التطبيق»
    for (final page in [('سياسة الخصوصية', 'privacy'), ('شروط الاستخدام', 'terms'), ('الدعم والمساعدة', 'support')]) {
      if (!await tap(t, [page.$1], what: 'فتح ${page.$2}')) continue;
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 200));
        if (find.text(page.$1).evaluate().length > 1) break;
      }
      await settle(t);
      await shot(t, page.$2);
      await back(t);
      await settle(t);
    }

    // ٢) الاشتراك
    await scrollSettingsToEnd(t);
    await tapKey(t, 'settings_subscription', what: 'فتح الاشتراك');
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 200));
      if (find.textContaining('اشتراك').evaluate().isNotEmpty) break;
    }
    await settle(t);
    await shot(t, 'subscription');
    if (await tap(t, ['استعادة عملية شراء'], what: 'استعادة الشراء')) {
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await shot(t, 'subscription_restore');
    }
    await back(t);
    await settle(t);

    // ٤) مسار الرجوع: نفتح شاشة، نرجع، ونتأكد إننا رجعنا للرئيسية
    Future<void> walkBack(String name, Future<void> Function() open, Finder homeMarker) async {
      await open();
      await settle(t);
      await shot(t, '${name}_in');
      await back(t);
      await settle(t);
      for (var i = 0; i < 25; i++) {
        if (homeMarker.evaluate().isNotEmpty) break;
        await t.pump(const Duration(milliseconds: 200));
      }
      if (homeMarker.evaluate().isEmpty) problems.add('الرجوع من $name مرجّعش للرئيسية');
      await shot(t, '${name}_out');
    }

    await walkBack('back_settings', () async {
      await tapKey(t, 'btn_settings', what: 'فتح الإعدادات للرجوع');
    }, find.text('فاتورة جديدة'));

    await walkBack('back_customers', () async {
      await tapKey(t, 'btn_settings', what: 'فتح الإعدادات');
      await tapKey(t, 'settings_customers', what: 'فتح العملاء');
      await settle(t);
      await back(t); // من العملاء للإعدادات
      await settle(t);
    }, find.text('حذف الحساب وكل البيانات'));

    debugPrint('PROBLEMS> ${problems.isEmpty ? 'none' : problems.join(' | ')}');
    expect(problems, isEmpty, reason: problems.join(' | '));
  });
}
