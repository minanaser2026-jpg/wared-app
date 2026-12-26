// فحص مسار حذف الحساب من الواجهة الحقيقية على محاكي/جهاز:
// إنشاء حساب من شاشة «المزامنة»، ثم حذفه من شاشة «الإعدادات» ← «حذف الحساب وكل البيانات»،
// ثم التأكد إن التطبيق خرج من الحساب. الأوراكل (فايربيز) بيتأكد من برّه إن الحساب مابقاش موجود.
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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('إنشاء حساب ثم حذفه من الإعدادات', (tester) async {
    final email = 'waredios${DateTime.now().millisecondsSinceEpoch}@example.com';
    const pass = 'Wared2026qa';
    print('UI-TEST email=$email');

    app.main();

    // أول تشغيل: التطبيق بيعرض شاشة تعريف بأربع خطوات. بنستنى لحد ما تظهر،
    // وبنتخطاها زي ما المستخدم بيعمل، وبعدها بنستنى الشاشة الرئيسية.
    var ready = false;
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      if (find.text('تخطي').evaluate().isNotEmpty) {
        print('UI-ONBOARDING=shown');
        await tester.tap(find.text('تخطي'));
        await settle(tester, 3);
        continue;
      }
      if (find.byKey(const Key('btn_settings')).evaluate().isNotEmpty) {
        ready = true;
        break;
      }
    }
    print('UI-READY=$ready');
    expect(ready, isTrue, reason: 'الشاشة الرئيسية مش ظاهرة بعد 45 ثانية');

    // الإعدادات ← المزامنة السحابية
    expect(find.byKey(const Key('btn_settings')), findsOneWidget,
        reason: 'زر الإعدادات مش ظاهر على الشاشة الرئيسية');
    await tester.tap(find.byKey(const Key('btn_settings')));
    await settle(tester, 2);
    expect(find.text('المزامنة السحابية'), findsWidgets);
    await tester.tap(find.text('المزامنة السحابية').first);
    await settle(tester, 3);

    // تحويل الشاشة لوضع إنشاء حساب
    await tester.tap(find.byKey(const Key('sync_toggle_mode')));
    await settle(tester, 1);
    expect(find.text('إنشاء حساب'), findsWidgets);

    await tester.enterText(find.byKey(const Key('sync_email')), email);
    await settle(tester, 1);
    await tester.enterText(find.byKey(const Key('sync_password')), pass);
    await settle(tester, 1);
    await tester.tap(find.byKey(const Key('sync_signin')));
    await settle(tester, 14);

    final signedIn = find.byKey(const Key('sync_signout')).evaluate().isNotEmpty;
    print('UI-SIGNUP=${signedIn ? 'OK' : 'FAIL'} email=$email');
    expect(signedIn, isTrue, reason: 'الحساب ماتعملش من شاشة المزامنة');

    // رجوع للإعدادات، وتزحلق لآخر الصفحة لحد صف الحذف
    await tester.pageBack();
    await settle(tester, 2);
    final del = find.byKey(const Key('settings_delete'));
    await tester.dragUntilVisible(del, find.byType(ListView).first, const Offset(0, -320));
    await settle(tester, 1);
    expect(del, findsOneWidget, reason: 'صف حذف الحساب مش موجود في الإعدادات');

    await tester.tap(del);
    await settle(tester, 3);
    expect(find.text('تأكيد أخير'), findsNothing);
    await tester.tap(find.widgetWithText(TextButton, 'متابعة'));
    await settle(tester, 2);
    expect(find.text('تأكيد أخير'), findsOneWidget, reason: 'تأكيد الحذف التاني مش ظاهر');
    await tester.tap(find.widgetWithText(TextButton, 'حذف نهائي'));
    await settle(tester, 20);

    final done = find.textContaining('تم حذف').evaluate().isNotEmpty;
    final stillIn = find.byKey(const Key('sync_signout')).evaluate().isNotEmpty;
    print('UI-DELETE=${done ? 'OK' : 'FAIL'} still-signed-in=$stillIn email=$email');
    expect(done, isTrue, reason: 'مفيش رسالة نجاح للحذف');
    expect(stillIn, isFalse, reason: 'التطبيق لسه مسجّل الدخول بعد الحذف');
  });
}
