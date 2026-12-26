// صور شاشات «عن التطبيق» و«الاشتراك» على محاكي حقيقي.
// الاختبار بيفتح الشاشة ويسيبها ظاهرة ~18 ثانية، ولوب التصوير في الـworkflow
// بيلتقط كل ثانيتين — فاللقطات بتطلع من التطبيق نفسه مش من تصميم.
//
// التهيئة بتستخدم Flow المشترك (أول تشغيل: تعريف ← بيانات المحل ← الرئيسية)،
// لأن المحاكي بيبدأ من غير قاعدة بيانات.
import 'package:flutter/material.dart' hide Flow;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/ui/screens/about_screen.dart';
import 'package:wared/ui/screens/subscription_screen.dart';

import 'flow_helpers.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = Flow('شاشات إضافية');

  /// يسيب الشاشة ظاهرة مدة كافية للوب التصوير برّه التطبيق.
  Future<void> hold(WidgetTester t, int seconds) async {
    final end = DateTime.now().add(Duration(seconds: seconds));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }


  /// آخر صفوف الإعدادات (عن التطبيق) تحت شريط التنقل، فالضغط عليه من مكانه
  /// الأول بيقع على الشريط. بننزّل القائمة الأول لحد آخرها.
  Future<void> scrollSettingsToEnd(WidgetTester t) async {
    final list = find.byType(Scrollable);
    if (list.evaluate().isEmpty) return;
    for (var i = 0; i < 3; i++) {
      await t.drag(list.last, const Offset(0, -400));
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets('شاشة عن التطبيق', (t) async {
    try {
      await binding.convertFlutterSurfaceToImage();
      await t.pump();
    } catch (_) {}
    await f.boot(t);
    await f.openSettings(t);
    await scrollSettingsToEnd(t);
    await f.tapKey(t, 'settings_about', step: 'فتح عن التطبيق', fallback: ['عن التطبيق']);
    final opened = await f.waitFor(t, find.byType(AboutScreen), seconds: 20);
    expect(opened, isTrue, reason: 'شاشة عن التطبيق مفتحتش');
    await f.settle(t);
    await hold(t, 18);

    // تنزيل لآخر الشاشة عشان «ما الجديد» وحقوق النشر
    final scrollables = find.byType(Scrollable);
    if (scrollables.evaluate().isNotEmpty) {
      await t.drag(scrollables.last, const Offset(0, -700));
      await f.settle(t);
    }
    await hold(t, 18);
    f.verify();
  });

  testWidgets('شاشة الاشتراك', (t) async {
    await f.boot(t);
    await f.openSettings(t);
    await scrollSettingsToEnd(t);
    await f.tapKey(t, 'settings_subscription', step: 'فتح الاشتراك', fallback: ['الاشتراك']);
    final opened = await f.waitFor(t, find.byType(SubscriptionScreen), seconds: 20);
    expect(opened, isTrue, reason: 'شاشة الاشتراك مفتحتش');
    await f.settle(t);
    await hold(t, 18);

    // «استعادة عملية شراء» — نشوف رد التطبيق الفعلي
    final restore = find.text('استعادة عملية شراء');
    if (restore.evaluate().isNotEmpty) {
      await t.tap(restore.first, warnIfMissed: false);
      await f.settle(t);
      await hold(t, 12);
    }
    f.verify();
  });
}
