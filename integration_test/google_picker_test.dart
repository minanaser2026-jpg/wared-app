import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/main.dart' as app;
import 'flow_helpers.dart' as fh;

/// إثبات إن «تسجيل الدخول بحساب جوجل» بيفتح واجهة جوجل (اختيار أو إضافة حساب)
/// بدل الدخول الصامت بالحساب القديم. بنسجّل شاشة الجهاز من الـworkflow وقت
/// الضغط، لأن واجهة جوجل نافذة نظام مش جزء من رسم التطبيق.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = fh.Flow('gacc');
  var shot = 0;

  Future<void> snap(String name) async {
    shot++;
    final n = 'gp_${shot.toString().padLeft(2, '0')}_$name';
    try {
      await binding.takeScreenshot(n);
      debugPrint('SNAP> $n');
    } catch (e) {
      debugPrint('SNAP-FAIL> $n: $e');
    }
  }

  testWidgets('اختيار حساب جوجل', (t) async {
    app.main();
    await f.settle(t);
    if (Platform.isAndroid) {
      try {
        await binding.convertFlutterSurfaceToImage();
      } catch (e) {
        debugPrint('SURFACE-FAIL> $e');
      }
    }

    final gText = find.text('تسجيل الدخول بحساب جوجل');
    var ready = await f.waitFor(t, gText, seconds: 30);
    if (!ready) {
      // التطبيق مسجّل دخول: نروح الإعدادات ← المزامنة ← تسجيل الخروج.
      debugPrint('ON-SESSION> بنسجّل خروج الأول');
      final settings = find.byKey(const Key('btn_settings'));
      if (settings.evaluate().isEmpty) {
        await f.goHome(t);
      }
      await t.tap(find.byKey(const Key('btn_settings')).first, warnIfMissed: false);
      await t.pumpAndSettle();
      final syncRow = find.text('المزامنة السحابية');
      try {
        await t.scrollUntilVisible(syncRow, 300,
            scrollable: find.byType(Scrollable).first, maxScrolls: 20);
      } catch (e) {
        debugPrint('SCROLL-FAIL> $e');
      }
      if (syncRow.evaluate().isNotEmpty) {
        await t.ensureVisible(syncRow.first);
        await t.pumpAndSettle();
        await t.tap(syncRow.first, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 800));
      }
      final out = find.text('تسجيل الخروج');
      if (out.evaluate().isNotEmpty) {
        await t.tap(out.first, warnIfMissed: false);
        await t.pump(const Duration(seconds: 2));
      }
      await snap('after_signout');
      ready = await f.waitFor(t, gText, seconds: 15);
    }

    if (gText.evaluate().isEmpty) {
      f.dump(t, 'no-google-button');
    }
    expect(gText, findsWidgets, reason: 'زرار الدخول بجوجل لازم يكون على الشاشة');
    await snap('before_tap');
    await t.tap(gText.first, warnIfMissed: false);
    debugPrint('TAPPED-GOOGLE');
    // بنسيب واجهة جوجل تظهر — الـworkflow بيصوّر شاشة الجهاز في الوقت ده.
    for (var i = 0; i < 24; i++) {
      await t.pump(const Duration(milliseconds: 500));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    await snap('after_tap');
    debugPrint('GACC-DONE');
  });
}
