import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/main.dart' as app;
import 'flow_helpers.dart' as fh;

/// إثبات إن «الدخول بجوجل» بيفتح واجهة جوجل لاختيار الحساب بدل الدخول
/// الصامت بالحساب القديم. بنسجّل الشاشة قبل الضغط وبعده.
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
    var ready = await f.waitFor(t, find.byKey(const Key('btn_settings')), seconds: 40);
    if (!ready) {
      await f.goHome(t);
      ready = find.byKey(const Key('btn_settings')).evaluate().isNotEmpty;
    }
    expect(ready, isTrue, reason: 'الرئيسية لازم تكون جاهزة');

    // شاشة المزامنة من الإعدادات
    await t.tap(find.byKey(const Key('btn_settings')), warnIfMissed: false);
    await t.pumpAndSettle();
    final syncRow = find.text('المزامنة السحابية');
    try {
      await t.scrollUntilVisible(syncRow, 420,
          scrollable: find.byType(Scrollable).first, maxScrolls: 25);
    } catch (e) {
      debugPrint('SCROLL-FAIL> $e');
    }
    await t.ensureVisible(syncRow.first);
    await t.pumpAndSettle();
    await t.tap(syncRow.first, warnIfMissed: false);
    await t.pumpAndSettle();
    final onSync = await f.waitFor(
        t, find.text('نسخة على السحابة بين أجهزة المحل'), seconds: 10);
    if (!onSync) f.dump(t, 'sync-screen');
    expect(onSync, isTrue, reason: 'شاشة المزامنة لازم تفتح');
    await snap('sync');

    // تسجيل خروج لو فيه جلسة
    final out = find.text('تسجيل الخروج');
    if (out.evaluate().isNotEmpty) {
      await t.tap(out.first, warnIfMissed: false);
      await t.pumpAndSettle();
      await snap('signed_out');
    }

    final g = find.byKey(const Key('sync_google'));
    if (g.evaluate().isEmpty) {
      try {
        await t.scrollUntilVisible(g, 300,
            scrollable: find.byType(Scrollable).first, maxScrolls: 20);
      } catch (e) {
        debugPrint('SCROLL-FAIL> $e');
      }
    }
    expect(g, findsOneWidget, reason: 'زرار الدخول بجوجل لازم يكون موجود');
    await t.tap(g, warnIfMissed: false);
    // بنستنى واجهة جوجل تطلع (نافذة نظام) — مش بنقدر نقراها، فبنصوّر الجهاز
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 700));
      await Future<void>.delayed(const Duration(milliseconds: 700));
    }
    await snap('after_tap');
    await Future<void>.delayed(const Duration(seconds: 2));
    await snap('chooser');
    debugPrint('GACC-DONE');
  });
}
