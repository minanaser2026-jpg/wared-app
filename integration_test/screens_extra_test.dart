// صور شاشات «عن التطبيق» و«الاشتراك» على محاكي حقيقي.
// الاختبار بيفتح الشاشة ويسيبها ظاهرة ~18 ثانية، ولوب التصوير في الـworkflow
// بيلتقط كل ثانيتين — فاللقطات بتطلع من التطبيق نفسه مش من تصميم.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/main.dart' as app;

Future<void> settle(WidgetTester tester, int seconds) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// يستنى لحد ما الشرط يتحقق، بدل ما يفترض إن الشاشة جاهزة.
Future<bool> waitFor(WidgetTester tester, Finder f, {int seconds = 20}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 300));
    if (f.evaluate().isNotEmpty) return true;
  }
  return false;
}

/// ينزّل في القائمة اللي على الشاشة لحد ما الصف يبان. لو الشاشة مش قائمة
/// بيسيبها زي ما هي بدل ما يرمي استثناء.
Future<void> scrollTo(WidgetTester tester, Finder f) async {
  if (f.evaluate().isNotEmpty) return;
  final scrollables = find.byType(Scrollable);
  if (scrollables.evaluate().isEmpty) return;
  try {
    await tester.dragUntilVisible(f, scrollables.first, const Offset(0, -300));
  } catch (_) {
    // الصف مش موجود في الشاشة دي — اللي بينادي هو اللي بيقرر يفشل
  }
  await settle(tester, 1);
}

Future<void> openSettings(WidgetTester tester) async {
  // شاشة التعريف: «تخطي» لحد ما نوصل للرئيسية
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 500));
    final skip = find.text('تخطي');
    if (skip.evaluate().isNotEmpty) {
      await tester.tap(skip.first, warnIfMissed: false);
      await settle(tester, 2);
      continue;
    }
    if (find.byKey(const Key('btn_settings')).evaluate().isNotEmpty) break;
  }
  final btn = find.byKey(const Key('btn_settings'));
  expect(btn, findsOneWidget, reason: 'زرار الإعدادات مش موجود في الرئيسية');
  await tester.tap(btn.first, warnIfMissed: false);
  // الإعدادات بتفتح لما عنوانها يبان، مش بعد عدد ثواني ثابت
  final opened = await waitFor(tester, find.text('الإعدادات'), seconds: 25);
  expect(opened, isTrue, reason: 'شاشة الإعدادات مفتحتش');
  await settle(tester, 2);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('شاشة عن التطبيق', (tester) async {
    app.main();
    await openSettings(tester);

    final about = find.byKey(const Key('settings_about'));
    await scrollTo(tester, about);
    expect(about, findsOneWidget, reason: 'صف عن التطبيق مش موجود');
    await tester.tap(about.first, warnIfMissed: false);
    final opened = await waitFor(tester, find.text('عن التطبيق'), seconds: 25);
    expect(opened, isTrue, reason: 'شاشة عن التطبيق مفتحتش');
    await settle(tester, 3);
    print('SHOT about-top ${DateTime.now().millisecondsSinceEpoch}');
    await settle(tester, 18);

    // تنزيل لآخر الشاشة عشان «ما الجديد» وحقوق النشر
    final scrollables = find.byType(Scrollable);
    if (scrollables.evaluate().isNotEmpty) {
      await tester.drag(scrollables.first, const Offset(0, -700));
      await settle(tester, 2);
    }
    print('SHOT about-bottom ${DateTime.now().millisecondsSinceEpoch}');
    await settle(tester, 18);
  });

  testWidgets('شاشة الاشتراك', (tester) async {
    app.main();
    await openSettings(tester);

    final sub = find.byKey(const Key('settings_subscription'));
    await scrollTo(tester, sub);
    expect(sub, findsOneWidget, reason: 'صف الاشتراك مش موجود');
    await tester.tap(sub.first, warnIfMissed: false);
    await settle(tester, 8);
    print('SHOT subscription ${DateTime.now().millisecondsSinceEpoch}');
    await settle(tester, 18);

    // «استعادة عملية شراء» — نشوف رد التطبيق الفعلي
    final restore = find.text('استعادة عملية شراء');
    if (restore.evaluate().isNotEmpty) {
      await tester.tap(restore.first, warnIfMissed: false);
      await settle(tester, 8);
      print('SHOT subscription-restore ${DateTime.now().millisecondsSinceEpoch}');
      await settle(tester, 12);
    }
  });
}
