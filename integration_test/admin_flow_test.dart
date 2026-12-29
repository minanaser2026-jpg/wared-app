import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/main.dart' as app;
import 'flow_helpers.dart' as fh;

/// إثبات منطقة الإدارة على محاكي حقيقي: من الرئيسية ← الإعدادات ← الإدارة،
/// كود صاحب المحل، وبعدها شاشات الإدارة. صور من الجهاز نفسه.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = fh.Flow('admin');
  var shot = 0;

  Future<void> snap(String name) async {
    shot++;
    final n = 'ad_${shot.toString().padLeft(2, '0')}_$name';
    try {
      await binding.takeScreenshot(n);
      debugPrint('SNAP> $n');
    } catch (e) {
      debugPrint('SNAP-FAIL> $n: $e');
    }
  }

  testWidgets('منطقة الإدارة', (t) async {
    app.main();
    await f.settle(t);
    var ready = await f.waitFor(t, find.byKey(const Key('btn_settings')), seconds: 40);
    if (!ready) {
      await f.goHome(t);
      ready = find.byKey(const Key('btn_settings')).evaluate().isNotEmpty;
    }
    expect(ready, isTrue, reason: 'الرئيسية لازم تكون جاهزة');
    await snap('home');

    // جلسة الموظف: الزرار موجود في الرأس
    expect(find.byKey(const Key('btn_employee')), findsOneWidget);

    await t.tap(find.byKey(const Key('btn_settings')), warnIfMissed: false);
    await t.pumpAndSettle();
    await snap('settings');

    final admin = find.byKey(const Key('settings_admin'));
    if (admin.evaluate().isEmpty) {
      await t.dragUntilVisible(admin, find.byType(Scrollable).first, const Offset(0, -160),
          maxIteration: 20);
    }
    await t.tap(admin, warnIfMissed: false);
    await t.pumpAndSettle();
    await snap('gate');

    // أول مرة: الكود اللي بنكتبه هو اللي بيتحفظ
    for (final d in ['1', '2', '3', '4', '5', '6']) {
      final k = find.byKey(Key('pad_$d'));
      if (k.evaluate().isEmpty) break;
      await t.tap(k.first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 60));
    }
    await t.pumpAndSettle();
    await snap('after_pin');

    // لازم نكون في منطقة الإدارة
    expect(find.text('لوحة الإدارة'), findsWidgets, reason: 'منطقة الإدارة لازم تفتح');
    await t.pump(const Duration(milliseconds: 400));
    await snap('overview');

    // تاب الموظفين
    final empTab = find.byKey(const Key('admin_tab_1'));
    if (empTab.evaluate().isNotEmpty) {
      await t.tap(empTab.first, warnIfMissed: false);
      await t.pumpAndSettle();
      await snap('employees');
    }

    // تاب الموافقات
    final apprTab = find.byKey(const Key('admin_tab_2'));
    if (apprTab.evaluate().isNotEmpty) {
      await t.tap(apprTab.first, warnIfMissed: false);
      await t.pumpAndSettle();
      await snap('approvals');
    }

    debugPrint('ADMIN-DONE');
  });
}
