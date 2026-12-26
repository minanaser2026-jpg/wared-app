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
      final image = await boundary.toImage(pixelRatio: 1.2);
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
  Future<void> boot(WidgetTester t) async {
    try {
      final dir = await getDatabasesPath();
      await deleteDatabase(p.join(dir, 'wared.db'));
    } catch (_) {}
    final state = AppState();
    await state.init();
    await t.pumpWidget(RepaintBoundary(key: shotKey, child: WaredApp(state: state)));
    await settle(t);

    for (var page = 1; page <= 4; page++) {
      if (page < 4) await tap(t, ['التالي', 'ابدأ الآن'], what: 'صفحة $page');
    }
    await tap(t, ['ابدأ الآن'], what: 'أونبوردنج');
    await settle(t);

    await fill(t, 'اسم المحل', 'بقالة النور');
    await fill(t, 'رقم الهاتف', '01000000000');
    await fill(t, 'العنوان', 'شارع الجمهورية، المنيا');
    await tap(t, ['ابدأ', 'حفظ البيانات'], what: 'حفظ بيانات المحل');
    for (var i = 0; i < 20; i++) {
      if (find.text('فاتورة جديدة').evaluate().isNotEmpty) break;
      await settle(t);
    }
    if (find.text('فاتورة جديدة').evaluate().isEmpty) problems.add('الرئيسية مفتحتش بعد بيانات المحل');
  }

  Future<void> openSettings(WidgetTester t) async {
    await tapKey(t, 'btn_settings', what: 'أيقونة الإعدادات', fallback: ['settings']);
    final ok = find.text('حذف الحساب وكل البيانات').evaluate().isNotEmpty ||
        find.text('عن التطبيق').evaluate().isNotEmpty;
    if (!ok) problems.add('شاشة الإعدادات مفتحتش');
  }

  Future<void> startApp(WidgetTester t) async {
    try {
      await binding.convertFlutterSurfaceToImage();
      await t.pump();
    } catch (_) {}
    await boot(t);
    await openSettings(t);
  }

  testWidgets('شاشة عن التطبيق', (t) async {
    await startApp(t);
    await tapKey(t, 'settings_about', what: 'فتح عن التطبيق', fallback: ['عن التطبيق']);
    await settle(t);
    await shot(t, 'about_top');

    final scrollables = find.byType(Scrollable);
    if (scrollables.evaluate().isNotEmpty) {
      await t.drag(scrollables.last, const Offset(0, -600));
      await settle(t);
    }
    await shot(t, 'about_bottom');
    debugPrint('PROBLEMS> ${problems.isEmpty ? 'none' : problems.join(' | ')}');
    expect(problems, isEmpty, reason: problems.join(' | '));
  });

  testWidgets('شاشة الاشتراك', (t) async {
    await startApp(t);
    await tapKey(t, 'settings_subscription', what: 'فتح الاشتراك', fallback: ['الاشتراك']);
    await settle(t);
    await shot(t, 'subscription');
    final tapped = await tap(t, ['استعادة عملية شراء'], what: 'استعادة الشراء');
    if (tapped) {
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await shot(t, 'subscription_restore');
    }
    debugPrint('PROBLEMS> ${problems.isEmpty ? 'none' : problems.join(' | ')}');
    expect(problems, isEmpty, reason: problems.join(' | '));
  });

  testWidgets('الصفحات القانونية داخل التطبيق', (t) async {
    await startApp(t);
    for (final page in [('settings_privacy', 'privacy'), ('settings_terms', 'terms'), ('settings_support', 'support')]) {
      await tapKey(t, page.$1, what: 'فتح ${page.$2}');
      await settle(t);
      await shot(t, page.$2);
      await back(t);
      await settle(t);
    }
    debugPrint('PROBLEMS> ${problems.isEmpty ? 'none' : problems.join(' | ')}');
    expect(problems, isEmpty, reason: problems.join(' | '));
  });
}
