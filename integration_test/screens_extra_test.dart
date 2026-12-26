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

Future<void> scrollTo(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.dragUntilVisible(f, find.byType(ListView).first, const Offset(0, -300));
    await settle(tester, 1);
  }
}

Future<void> openSettings(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 500));
    if (find.text('تخطي').evaluate().isNotEmpty) {
      await tester.tap(find.text('تخطي'));
      await settle(tester, 3);
      continue;
    }
    if (find.byKey(const Key('btn_settings')).evaluate().isNotEmpty) break;
  }
  await tester.tap(find.byKey(const Key('btn_settings')));
  await settle(tester, 3);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('شاشة عن التطبيق', (tester) async {
    app.main();
    await openSettings(tester);

    final about = find.byKey(const Key('settings_about'));
    await scrollTo(tester, about);
    expect(about, findsOneWidget, reason: 'صف عن التطبيق مش موجود');
    await tester.tap(about);
    await settle(tester, 3);
    print('SHOT about-top ${DateTime.now().millisecondsSinceEpoch}');
    await settle(tester, 18);

    // تنزيل لآخر الشاشة عشان «ما الجديد» وحقوق النشر
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await settle(tester, 2);
    print('SHOT about-bottom ${DateTime.now().millisecondsSinceEpoch}');
    await settle(tester, 18);
  });

  testWidgets('شاشة الاشتراك', (tester) async {
    app.main();
    await openSettings(tester);

    final sub = find.text('الاشتراك');
    await scrollTo(tester, sub);
    expect(sub, findsWidgets, reason: 'صف الاشتراك مش موجود');
    await tester.tap(sub.first);
    await settle(tester, 8);
    print('SHOT subscription ${DateTime.now().millisecondsSinceEpoch}');
    await settle(tester, 18);

    // «استعادة عملية شراء» — نشوف رد التطبيق الفعلي
    final restore = find.text('استعادة عملية شراء');
    if (restore.evaluate().isNotEmpty) {
      await tester.tap(restore.first);
      await settle(tester, 8);
      print('SHOT subscription-restore ${DateTime.now().millisecondsSinceEpoch}');
      await settle(tester, 12);
    }
  });
}
