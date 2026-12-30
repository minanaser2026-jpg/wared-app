import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/main.dart' as app;
import 'package:wared/ui/widgets.dart';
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
    if (Platform.isAndroid) {
      try {
        await binding.convertFlutterSurfaceToImage();
      } catch (e) {
        debugPrint('SURFACE-FAIL> $e');
      }
    }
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

    // رمز المحل: زرار النسخ لازم يبان، والنسخ يوصل للحافظة فعلًا.
    final empRow = find.text('الموظفون والصلاحيات');
    try {
      await t.scrollUntilVisible(empRow, 420,
          scrollable: find.byType(Scrollable).first, maxScrolls: 25);
    } catch (e) {
      debugPrint('SCROLL-FAIL> $e');
    }
    if (empRow.evaluate().isNotEmpty) {
      await t.ensureVisible(empRow.first);
      await t.pumpAndSettle();
      await t.tap(empRow.first, warnIfMissed: false);
      await t.pumpAndSettle();
      final copyBtn = find.byKey(const Key('copy_store_code'));
      final seen = await f.waitFor(t, copyBtn, seconds: 8);
      if (!seen) f.dump(t, 'employees-code');
      expect(seen, isTrue, reason: 'زرار نسخ رمز المحل لازم يكون موجود');
      await snap('code_before');
      await t.tap(copyBtn.first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 700));
      // أندرويد بيمنع قراءة الحافظة من الاختبار، فالإثبات هنا ظهور تأكيد النسخ.
      final toast = find.text('تم نسخ رمز المحل');
      final copied = await f.waitFor(t, toast, seconds: 5);
      debugPrint('COPY-TOAST> ${copied}');
      expect(copied, isTrue, reason: 'تأكيد «تم نسخ رمز المحل» لازم يظهر');
      await snap('code_copied');
      // الرجوع للإعدادات بزرار الشاشة نفسه (مفيش back بتاع النظام هنا)
      final back = find.byType(WIconBtn);
      if (back.evaluate().isNotEmpty) {
        await t.tap(back.first, warnIfMissed: false);
        await t.pumpAndSettle();
      }
      await t.pumpAndSettle();
    }

    final admin = find.byKey(const Key('settings_admin'));
    // صف الإدارة تحت في قسم المحل — بننزل لحد ما يظهر.
    try {
      await t.scrollUntilVisible(
        admin,
        420,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 25,
      );
    } catch (e) {
      debugPrint('SCROLL-FAIL> $e');
    }
    await t.pumpAndSettle();
    await t.tap(admin, warnIfMissed: false);
    await t.pumpAndSettle();
    final onGate = await f.waitFor(t, find.text('اكتب كود صاحب المحل للدخول'), seconds: 8);
    if (!onGate) f.dump(t, 'admin-row');
    expect(onGate, isTrue, reason: 'بوابة الإدارة لازم تفتح من صف الإدارة');
    await snap('gate');

    // أول مرة: الكود اللي بنكتبه هو اللي بيتحفظ — كيبورد الأرقام في الشاشة
    for (final d in ['1', '2', '3', '4', '5', '6']) {
      final k = find.byKey(Key('gate_$d'));
      if (k.evaluate().isEmpty) {
        debugPrint('GATE-KEY-MISSING> $d');
        break;
      }
      await t.tap(k.first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 80));
    }
    await t.pumpAndSettle();
    await snap('after_pin');

    // لازم نكون في منطقة الإدارة (نظرة عامة فيها «مبيعات اليوم»)
    final inAdmin = await f.waitFor(t, find.text('مبيعات اليوم'), seconds: 8);
    if (!inAdmin) f.dump(t, 'after-pin');
    expect(inAdmin, isTrue, reason: 'منطقة الإدارة لازم تفتح بعد الكود');
    await t.pump(const Duration(milliseconds: 400));
    await snap('overview');
    // ننزل لآخر «آخر نشاط» ونتأكد إن آخر سطر بيبان كامل فوق شريط التنقل.
    try {
      final sc = find.byType(Scrollable);
      if (sc.evaluate().isNotEmpty) {
        await t.drag(sc.first, const Offset(0, -600));
        // مش بنستخدم pumpAndSettle: شاشة النظرة العامة فيها نبض مستمر مش بيخلص.
        await t.pump(const Duration(milliseconds: 700));
      }
    } catch (e) {
      debugPrint('SCROLL-END-FAIL> $e');
    }
    await snap('overview_bottom');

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

    debugPrint('HOLD-FOR-CAPTURE');
    // بنسيب الشاشة ثابتة شوية عشان تصوير الجهاز الحقيقي يلحق يلقطها.
    await Future<void>.delayed(const Duration(seconds: 12));
    debugPrint('ADMIN-DONE');
    // بناء المسار بيفتح مقبض semantics؛ لازم يتقفل قبل نهاية الاختبار.
    app.walkSemantics?.dispose();
    app.walkSemantics = null;
  });
}
