// فحص مسار حذف الحساب من الواجهة الحقيقية على محاكي/جهاز:
// تخطي شاشة التعريف، إنشاء حساب من شاشة «المزامنة»، ثم حذفه من شاشة «الإعدادات»
// ← «حذف الحساب وكل البيانات»، والتأكد إن التطبيق خرج من الحساب.
// الأوراكل (فايربيز) بيتأكد من برّه إن الحساب مابقاش موجود.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/app.dart';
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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('إنشاء حساب ثم حذفه من الإعدادات', (tester) async {
    final email = 'waredios${DateTime.now().millisecondsSinceEpoch}@example.com';
    const pass = 'Wared2026qa';
    print('UI-TEST email=$email');

    app.main();

    // أول تشغيل: شاشة تعريف بأربع خطوات. بنستناها تظهر، وبنعمل زي المستخدم: «تخطي».
    var sawOnboarding = false;
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      if (find.text('تخطي').evaluate().isNotEmpty) {
        sawOnboarding = true;
        break;
      }
      if (i > 20 && find.byKey(const Key('btn_settings')).evaluate().isNotEmpty) break;
    }
    print('UI-ONBOARDING=${sawOnboarding ? 'shown' : 'none'}');
    if (sawOnboarding) {
      await tester.tap(find.text('تخطي'));
      await settle(tester, 4);
    }

    // بعد التخطي بييجي «بيانات المحل» (أول تشغيل). بنكتب اسم محل حقيقي ونضغط «ابدأ».
    if (find.text('بيانات المحل').evaluate().isNotEmpty) {
      print('UI-STORE-SETUP=shown');
      await tester.enterText(find.byType(TextField).first, 'بقالة الفحص');
      await settle(tester, 1);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester, 1);
      await tester.tap(find.text('ابدأ'));
      await settle(tester, 5);
    }

    // الشاشة الرئيسية: زر الإعدادات
    var ready = false;
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      if (find.text('تخطي').evaluate().isEmpty &&
          find.byKey(const Key('btn_settings')).evaluate().isNotEmpty) {
        ready = true;
        break;
      }
    }
    print('UI-READY=$ready');
    expect(ready, isTrue, reason: 'الشاشة الرئيسية مش ظاهرة');

    // الإعدادات ← المزامنة السحابية
    await tester.tap(find.byKey(const Key('btn_settings')));
    await settle(tester, 3);
    final syncRow = find.byKey(const Key('settings_sync'));
    await scrollTo(tester, syncRow);
    expect(syncRow, findsOneWidget, reason: 'صف المزامنة السحابية مش موجود في الإعدادات');
    await tester.tap(syncRow);
    await settle(tester, 3);

    // تحويل الشاشة لوضع إنشاء حساب
    expect(find.byKey(const Key('sync_toggle_mode')), findsOneWidget);
    await tester.tap(find.byKey(const Key('sync_toggle_mode')));
    await settle(tester, 1);
    expect(find.text('إنشاء حساب'), findsWidgets);

    await tester.enterText(find.byKey(const Key('sync_email')), email);
    await settle(tester, 1);
    await tester.enterText(find.byKey(const Key('sync_password')), pass);
    await settle(tester, 1);
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester, 1);
    await tester.tap(find.byKey(const Key('sync_signin')));

    // التسجيل بيبعت رسالة تأكيد على البريد بعد إنشاء الحساب، فالشاشة بتفضل مشغولة
    // لحد ما الطلب يخلص — بنستنى ظهور زر «تسجيل الخروج» بدل مدة ثابتة.
    var signedIn = false;
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      if (find.byKey(const Key('sync_signout')).evaluate().isNotEmpty) {
        signedIn = true;
        break;
      }
    }
    // حالة المزامنة الحقيقية من الكنترولر نفسه — مش من نص الشاشة
    try {
      final ctx = tester.element(find.byType(Scaffold).first);
      final st = AppScope.of(ctx);
      print('UI-SYNC status=${st.sync.status} email=${st.sync.email} '
          'busy=${st.sync.busy} error=${st.sync.error}');
    } catch (e) {
      print('UI-SYNC unavailable: $e');
    }
    final visible = find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data)
        .whereType<String>()
        .take(30)
        .join(' | ');
    print('UI-SCREEN-TEXTS=$visible');
    print('UI-SIGNUP=${signedIn ? 'OK' : 'FAIL'} email=$email');
    expect(signedIn, isTrue, reason: 'الحساب ماتعملش من شاشة المزامنة');

    // رجوع للإعدادات، وتزحلق لصف الحذف
    // رجوع من شاشة المزامنة بزر الهيدر الحقيقي (التطبيق مش بيستخدم AppBar)
    await tester.tap(find.byKey(const Key('btn_back')).first);
    await settle(tester, 2);
    final del = find.byKey(const Key('settings_delete'));
    await scrollTo(tester, del);
    expect(del, findsOneWidget, reason: 'صف حذف الحساب مش موجود في الإعدادات');

    // الضغط على الصف بيفتح حوارين متتاليين. بنتأكد إن الأول فتح فعلاً
    // (الضغطة ممكن تقع بره الصف لو القائمة لسه بتتحرك).
    var dialog = false;
    for (var i = 0; i < 10 && !dialog; i++) {
      await tester.ensureVisible(del);
      await settle(tester, 1);
      await tester.tap(del, warnIfMissed: false);
      await settle(tester, 2);
      dialog = find.text('متابعة').evaluate().isNotEmpty;
    }
    print('UI-DIALOG1=$dialog');
    expect(dialog, isTrue, reason: 'حوار تأكيد الحذف مش ظاهر');
    await tester.tap(find.text('متابعة').last);
    await settle(tester, 3);
    final second = find.text('حذف نهائي');
    print('UI-DIALOG2=${second.evaluate().isNotEmpty}');
    expect(second, findsWidgets, reason: 'تأكيد الحذف التاني مش ظاهر');
    await tester.tap(second.last);

    // رسالة النجاح (SnackBar) بتظهر ٦ ثواني بس، فلازم نتلقطها في الوقت
    var done = false;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      if (find.textContaining('تم حذف').evaluate().isNotEmpty) {
        done = true;
        break;
      }
    }
    await settle(tester, 3);
    final stillIn = find.byKey(const Key('sync_signout')).evaluate().isNotEmpty;
    print('UI-DELETE=${done ? 'OK' : 'FAIL'} still-signed-in=$stillIn email=$email');
    expect(done, isTrue, reason: 'مفيش رسالة نجاح للحذف');
    expect(stillIn, isFalse, reason: 'التطبيق لسه مسجّل الدخول بعد الحذف');
  });
}
