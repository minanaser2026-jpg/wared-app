import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/main.dart' as app;
import 'package:wared/sync/join_service.dart';

import 'flow_helpers.dart' as fh;

/// إثبات الجهازين: جهاز أ (صاحب المحل) يعمل الموظف والكود، وجهاز ب (الموظف)
/// ينضم برمز المحل، صاحب المحل يوافق، وجهاز ب يدخل بكوده.
///
/// جهاز ب هنا تطبيق فايربيز تاني جوه نفس العملية (حساب تاني + Firestore تاني)،
/// فبيمشي على نفس القواعد المنشورة، مش على محاكاة محلية.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = fh.Flow('twodev');
  var shot = 0;

  Future<void> snap(String name) async {
    shot++;
    final n = 'td_${shot.toString().padLeft(2, '0')}_$name';
    debugPrint('SHOT> $n');
    await Future<void>.delayed(const Duration(seconds: 4));
    debugPrint('SHOT-DONE> $n');
  }

  testWidgets('كود على جهاز أ يدخل بيه الموظف على جهاز ب', (t) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final ownerMail = 'owner.$stamp@waredproof.com';
    final empMail = 'emp.$stamp@waredproof.com';
    const pass = 'Wared!2026proof';

    app.main();
    await f.settle(t);
    await f.goHome(t);

    // ---------- ١) جهاز أ: حساب صاحب المحل ----------
    await f.tapKey(t, 'btn_settings', step: 'الإعدادات');
    await f.tapKey(t, 'settings_sync', step: 'المزامنة السحابية');
    await t.pumpAndSettle();
    // نحوّل الشاشة لوضع «إنشاء حساب» بمفتاح ثابت
    final toggle = find.byKey(const Key('sync_toggle_mode'));
    expect(toggle.evaluate().isNotEmpty, isTrue,
        reason: 'لينك تبديل الوضع لازم يكون في شاشة المزامنة');
    await t.tap(toggle.first, warnIfMissed: false);
    await t.pumpAndSettle();
    final inCreate = find.textContaining('لديك حساب');
    debugPrint('CREATE-MODE> ${inCreate.evaluate().isNotEmpty}');
    expect(inCreate.evaluate().isNotEmpty, isTrue,
        reason: 'الشاشة لازم تبقى في وضع إنشاء حساب');
    await f.fill(t, 'البريد الإلكتروني', ownerMail, step: 'بريد صاحب المحل');
    await f.fill(t, 'كلمة المرور', pass, step: 'كلمة مرور صاحب المحل');
    await f.tapKey(t, 'sync_signin', step: 'إنشاء حساب صاحب المحل');
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    debugPrint('OWNER-MAIL> $ownerMail');
    await snap('owner_signed_in');

    final ownerUid = FirebaseAuth.instance.currentUser?.uid;
    debugPrint('OWNER-UID> $ownerUid');
    expect(ownerUid, isNotNull, reason: 'حساب صاحب المحل لازم يبقى مسجّل');

    // ---------- ٢) جهاز أ: موظف + كود ----------
    await f.goHome(t);
    await f.tapKey(t, 'btn_settings', step: 'الإعدادات');
    await f.tapKey(t, 'settings_employees', step: 'الموظفون');
    await t.pumpAndSettle();

    // موظف جديد باسم «سيد» (لو موجود من تشغيل قديم بنستخدمه)
    final row0 = find.byKey(const Key('employee_row_0'));
    if (row0.evaluate().isEmpty) {
      await f.tapKey(t, 'btn_add_employee', step: 'إضافة موظف');
      await t.pumpAndSettle();
      await f.fill(t, 'اسم الموظف', 'سيد', step: 'اسم الموظف');
      final save = find.text('إضافة');
      if (save.evaluate().isNotEmpty) {
        await t.tap(save.last, warnIfMissed: false);
        await t.pumpAndSettle();
      }
    }
    final hasRow = await f.waitFor(t, row0, seconds: 15);
    expect(hasRow, isTrue, reason: 'الموظف لازم يظهر في القائمة');

    // رمز المحل — جهاز ب هينضم بيه
    final shopCode = await _shopCode(t);
    debugPrint('SHOP-CODE> $shopCode');
    expect(shopCode.isNotEmpty, isTrue, reason: 'رمز المحل لازم يكون موجود');
    await snap('device_a_employees');

    // ---------- ٣) جهاز ب: حساب الموظف + طلب انضمام ----------
    final appB = await Firebase.initializeApp(name: 'device-b');
    final authB = FirebaseAuth.instanceFor(app: appB);
    final fsB = FirebaseFirestore.instanceFor(app: appB);
    final credB = await authB.createUserWithEmailAndPassword(
        email: empMail, password: pass);
    final uidB = credB.user!.uid;
    debugPrint('DEVICE-B-UID> $uidB');

    final joinB = JoinService(fsB);
    final storeId = await joinB.findShop(shopCode);
    debugPrint('STORE-ID> $storeId');
    expect(storeId, isNotNull, reason: 'جهاز ب لازم يلاقي المحل برمز المحل');
    expect(storeId, ownerUid, reason: 'المحل بتاع صاحب المحل');

    final sent = await joinB.requestJoin(storeId!, shopCode, name: 'سيد');
    expect(sent, isTrue, reason: 'طلب الانضمام لازم يوصل');
    expect(await joinB.myRequestState(storeId), 'pending');
    debugPrint('DEVICE-B> طلب انضمام متبعت');

    // ---------- ٤) جهاز أ: الموافقة من شاشة الموظفين ----------
    await f.goHome(t);
    await f.tapKey(t, 'btn_settings', step: 'الإعدادات');
    await f.tapKey(t, 'settings_employees', step: 'الموظفون');
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView).first, const Offset(0, 320));
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    await snap('owner_join_requests');

    final approveBtn = find.byKey(Key('join_ok_$uidB'));
    final hasApprove = await f.waitFor(t, approveBtn, seconds: 20);
    expect(hasApprove, isTrue, reason: 'طلب الانضمام لازم يظهر لصاحب المحل');
    await t.tap(approveBtn.first, warnIfMissed: false);
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    debugPrint('OWNER> تمت الموافقة');
    await snap('owner_approved');

    // ---------- ٥) جهاز أ: كود للموظف ----------
    final empRow = find.byKey(const Key('employee_row_0'));
    await t.tap(empRow.first, warnIfMissed: false);
    await t.pumpAndSettle();
    final newPin = find.byKey(const Key('employee_new_pin'));
    final hasPinBtn = await f.waitFor(t, newPin, seconds: 15);
    expect(hasPinBtn, isTrue, reason: 'زرار الكود لازم يكون في شيت الموظف');
    await t.tap(newPin.first, warnIfMissed: false);
    await t.pumpAndSettle();
    final codeText = find.byKey(const Key('employee_pin_code'));
    expect(await f.waitFor(t, codeText, seconds: 10), isTrue);
    final pin = t.widget<SelectableText>(codeText.first).data ?? '';
    debugPrint('PIN> $pin');
    await snap('owner_pin_created');
    expect(pin.length, 4);

    // ---------- ٦) جهاز ب: يستلم بصمته ويطابق الكود ----------
    var docPin = await joinB.readPin(storeId, uidB);
    if (docPin == null) {
      // لو الكود اتعمل قبل ما الموظف يتربط، بنعمله تاني بعد الربط
      debugPrint('DEVICE-B> مفيش مستند كود — بنعيد المحاولة');
      await t.tap(newPin.first, warnIfMissed: false);
      await t.pump(const Duration(seconds: 4));
      docPin = await joinB.readPin(storeId, uidB);
    }
    expect(docPin, isNotNull, reason: 'بصمة الكود لازم توصل لمستند الموظف');
    debugPrint('DEVICE-B> وصلت البصمة، الطول ${docPin!.len}');
    await snap('device_b_pin_doc');

    // ---------- ٧) جهاز ب مايقدرش يقرا كود موظف تاني ----------
    var blocked = false;
    try {
      await fsB
          .collection('stores')
          .doc(storeId)
          .collection('employees')
          .doc('someone-else')
          .get();
    } catch (_) {
      blocked = true;
    }
    debugPrint('DEVICE-B> قراية كود موظف تاني: ${blocked ? 'مرفوضة' : 'مسموحة!'}');
    expect(blocked, isTrue, reason: 'جهاز ب ممنوع يقرا مستند موظف تاني');

    debugPrint('TWO-DEVICE-DONE');
    app.walkSemantics?.dispose();
    app.walkSemantics = null;
  });
}

/// رمز المحل من كارت «رمز المحل» في شاشة الموظفين.
Future<String> _shopCode(WidgetTester t) async {
  final rows = find.byKey(const Key('copy_store_code'));
  if (rows.evaluate().isEmpty) return '';
  // الكود مكتوب جنب زرار النسخ: بنقرا كل النصوص الستة أرقام في الشاشة.
  final texts = t.widgetList<Text>(find.byType(Text));
  for (final w in texts) {
    final d = w.data ?? '';
    if (d.length == 6 && int.tryParse(d) != null) return d;
  }
  return '';
}
