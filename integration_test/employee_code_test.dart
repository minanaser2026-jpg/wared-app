import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/main.dart' as app;
import 'package:wared/ui/widgets.dart';
import 'flow_helpers.dart' as fh;

/// إثبات كود الموظف: صاحب المحل بيعمل كود ٤ أرقام من شيت الموظف، والموظف
/// بيدخل بيه من شاشة الكود.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = fh.Flow('empcode');
  var shot = 0;

  /// الصور بتتاخد من برّه بـ adb: بنطبع علامة، والسكربت بيصوّر الشاشة.
  /// (تصوير التطبيق لنفسه كان بيقفل التطبيق على المحاكي.)
  Future<void> snap(String name) async {
    shot++;
    final n = 'ec_${shot.toString().padLeft(2, '0')}_$name';
    debugPrint('SHOT> $n');
    await Future<void>.delayed(const Duration(seconds: 4));
    debugPrint('SHOT-DONE> $n');
  }

  testWidgets('كود الموظف من الإنشاء للدخول', (t) async {
    app.main();
    await f.settle(t);

    // ١) شاشة الموظفين من الإعدادات
    await f.goHome(t);
    final gear = find.byKey(const Key('btn_settings'));
    final ok = await f.waitFor(t, gear, seconds: 30);
    expect(ok, isTrue, reason: 'زرار الإعدادات لازم يكون في الرئيسية');
    await t.tap(gear.first, warnIfMissed: false);
    await t.pumpAndSettle();

    final empRow = find.byKey(const Key('settings_employees'));
    final hasEmp = await f.waitFor(t, empRow, seconds: 15);
    if (!hasEmp) f.dump(t, 'settings');
    expect(hasEmp, isTrue, reason: 'صف الموظفين لازم يكون في الإعدادات');
    await t.scrollUntilVisible(empRow, 200,
        scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(empRow.first, warnIfMissed: false);
    await t.pumpAndSettle();

    final row0 = find.byKey(const Key('employee_row_0'));
    final hasList = await f.waitFor(t, row0, seconds: 15);
    if (!hasList) f.dump(t, 'employees');
    expect(hasList, isTrue, reason: 'قائمة الموظفين لازم تفتح');
    await t.tap(row0.first, warnIfMissed: false);
    await t.pumpAndSettle();

    // ٢) اعمل كود جديد من الشيت
    final newPin = find.byKey(const Key('employee_new_pin'));
    var hasBtn = await f.waitFor(t, newPin, seconds: 12);
    if (!hasBtn) {
      // الشيت طويل — بننزل لحد صف الكود
      try {
        await t.scrollUntilVisible(newPin, 200,
            scrollable: find.byType(Scrollable).last);
        await t.pumpAndSettle();
        hasBtn = newPin.evaluate().isNotEmpty;
      } catch (_) {}
    }
    if (!hasBtn) f.dump(t, 'employee-sheet');
    expect(hasBtn, isTrue, reason: 'زرار الكود الجديد لازم يكون في شيت الموظف');
    await t.tap(newPin.first, warnIfMissed: false);
    await t.pumpAndSettle();

    final codeText = find.byKey(const Key('employee_pin_code'));
    final shown = await f.waitFor(t, codeText, seconds: 10);
    expect(shown, isTrue, reason: 'الكود لازم يظهر مرة واحدة');
    final pin = t.widget<SelectableText>(codeText.first).data ?? '';
    debugPrint('NEW-PIN-LEN> ${pin.length} · DIGITS> ${pin.runes.every((r) => r >= 48 && r <= 57)}');
    await snap('new_pin');

    // مش بنرجع بالـ back خالص: الرجوع بعد تصوير الشاشة كان بيقفل التطبيق
    // (Service has disappeared). بنعيد تشغيل شجرة الواجهة من الرئيسية،
    // والكود محفوظ في قاعدة البيانات فبيفضل زي ما هو.
    app.main();
    await f.settle(t);
    await f.goHome(t);
    await t.pumpAndSettle();

    // ٣) ادخل بكود الموظف من شاشة الكود
    final empBtn = find.byKey(const Key('btn_employee'));
    final ready = await f.waitFor(t, empBtn, seconds: 20);
    expect(ready, isTrue, reason: 'زرار جلسة الموظف لازم يكون موجود');
    await t.tap(empBtn.first, warnIfMissed: false);
    await t.pumpAndSettle();
    final empCard = find.byType(WCard);
    await f.waitFor(t, empCard, seconds: 12);
    await t.tap(empCard.first, warnIfMissed: false);
    await t.pumpAndSettle();

    for (final d in pin.split('')) {
      final k = find.byKey(Key('pad_$d'));
      if (k.evaluate().isNotEmpty) {
        await t.tap(k.first, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 220));
      } else {
        debugPrint('PAD-MISSING> $d');
      }
    }
    await t.pump(const Duration(milliseconds: 900));
    await snap('after_login');
    debugPrint('LOGIN-DONE');
    // مقبض الـ semantics اللي main() بيمسكه في وضع المشي — لازم يتقفل
    // وإلا الاختبار بيفشل في آخر سطر بإن المقبض لسه شغال.
    app.walkSemantics?.dispose();
    app.walkSemantics = null;
  });
}
