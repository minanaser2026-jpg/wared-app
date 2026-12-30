import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/main.dart' as app;
import 'package:wared/ui/code_boxes.dart';
import 'flow_helpers.dart' as fh;

/// إثبات بوابة الإدارة: ٦ خانات على خط رفيع جوه عرض الشاشة + كيبورد الأرقام.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = fh.Flow('gate');
  var shot = 0;

  Future<void> snap(String name) async {
    shot++;
    final n = 'gt_${shot.toString().padLeft(2, '0')}_$name';
    try {
      await binding.takeScreenshot(n);
      debugPrint('SNAP> $n');
    } catch (e) {
      debugPrint('SNAP-FAIL> $n: $e');
    }
  }

  testWidgets('بوابة الإدارة', (t) async {
    app.main();
    await f.settle(t);
    if (Platform.isAndroid) {
      try {
        await binding.convertFlutterSurfaceToImage();
      } catch (e) {
        debugPrint('SURFACE-FAIL> $e');
      }
    }

    final settings = find.byKey(const Key('btn_settings'));
    var ready = await f.waitFor(t, settings, seconds: 40);
    if (!ready) {
      await f.goHome(t);
      ready = find.byKey(const Key('btn_settings')).evaluate().isNotEmpty;
    }
    expect(ready, isTrue, reason: 'الرئيسية لازم تكون جاهزة');
    await t.tap(settings.first, warnIfMissed: false);
    await t.pumpAndSettle();

    final adminRow = find.byKey(const Key('settings_admin'));
    try {
      await t.scrollUntilVisible(adminRow, 380,
          scrollable: find.byType(Scrollable).first, maxScrolls: 25);
    } catch (e) {
      debugPrint('SCROLL-FAIL> $e');
    }
    if (adminRow.evaluate().isEmpty) f.dump(t, 'settings');
    expect(adminRow, findsOneWidget, reason: 'صف الإدارة لازم يكون في الإعدادات');
    await t.tap(adminRow.first, warnIfMissed: false);
    await t.pumpAndSettle();

    final boxes = find.byType(CodeBoxes);
    final onGate = await f.waitFor(t, boxes, seconds: 10);
    if (!onGate) f.dump(t, 'gate');
    expect(onGate, isTrue, reason: 'بوابة الإدارة لازم تفتح');
    await t.pump(const Duration(milliseconds: 400));
    // لصق حقيقي: الحافظة فيها كود، وضغط مطول على الخانات بيملاها.
    await Clipboard.setData(const ClipboardData(text: '٩١٢ ٣٤٥'));
    await t.pump(const Duration(milliseconds: 200));
    final hold = await t.startGesture(t.getCenter(boxes.first));
    await t.pump(const Duration(milliseconds: 700));
    await hold.up();
    await t.pump(const Duration(milliseconds: 600));
    final action = find.byKey(const Key('gate_paste_action'));
    final menuShown = action.evaluate().isNotEmpty;
    debugPrint('GATE-PASTE-MENU> $menuShown');
    await t.pump(const Duration(milliseconds: 500));
    await snap('gate_paste_menu');
    if (menuShown) {
      await t.tap(action.first);
      await t.pump(const Duration(milliseconds: 700));
    }
    final filled = ['9', '1', '2', '3', '4', '5']
        .every((d) => find.text(d).evaluate().isNotEmpty);
    final said = find.text('تم اللصق').evaluate().isNotEmpty;
    debugPrint('GATE-PASTE-OK> $filled · MSG> $said');
    await snap('gate_paste');
    await snap('gate');
    debugPrint('GATE-READY');
    await Future<void>.delayed(const Duration(seconds: 10));

    // كتابة ٦ أرقام من الكيبورد اللي جوه الشاشة
    for (final d in ['1', '2', '3', '4', '5', '6']) {
      final k = find.byKey(Key('gate_$d'));
      if (k.evaluate().isEmpty) {
        debugPrint('GATE-KEY-MISSING> $d');
        break;
      }
      await t.tap(k.first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 120));
    }
    await t.pump(const Duration(milliseconds: 800));
    final inAdmin = await f.waitFor(t, find.text('مبيعات اليوم'), seconds: 10);
    debugPrint('GATE-OPENED> $inAdmin');
    await snap('after_code');
    debugPrint('GATE-DONE');
  });
}
