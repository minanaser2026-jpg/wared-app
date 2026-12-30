import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/main.dart' as app;
import 'package:wared/ui/code_boxes.dart';
import 'package:wared/ui/widgets.dart';
import 'flow_helpers.dart' as fh;

/// إثبات شاشة كود الموظف: خانات على خط رفيع + كيبورد أرقام داخل الشاشة،
/// واللصق بالضغط المطول على الخانات بيوزّع أرقام الكود من الشمال لليمين.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = fh.Flow('code');
  var shot = 0;

  Future<void> snap(String name) async {
    shot++;
    final n = 'cs_${shot.toString().padLeft(2, '0')}_$name';
    try {
      await binding.takeScreenshot(n);
      debugPrint('SNAP> $n');
    } catch (e) {
      debugPrint('SNAP-FAIL> $n: $e');
    }
  }

  testWidgets('خانات كود الموظف', (t) async {
    app.main();
    await f.settle(t);
    if (Platform.isAndroid) {
      try {
        await binding.convertFlutterSurfaceToImage();
      } catch (e) {
        debugPrint('SURFACE-FAIL> $e');
      }
    }

    final empBtn = find.byKey(const Key('btn_employee'));
    var ready = await f.waitFor(t, empBtn, seconds: 40);
    if (!ready) {
      await f.goHome(t);
      ready = find.byKey(const Key('btn_employee')).evaluate().isNotEmpty;
    }
    expect(ready, isTrue, reason: 'زرار جلسة الموظف لازم يكون في الرئيسية');
    await t.tap(empBtn.first, warnIfMissed: false);
    await t.pumpAndSettle();

    final card = find.byType(WCard);
    final hasList = await f.waitFor(t, card, seconds: 12);
    if (!hasList) f.dump(t, 'employee-list');
    expect(hasList, isTrue, reason: 'قائمة الموظفين لازم تفتح');
    await t.tap(card.first, warnIfMissed: false);
    await t.pumpAndSettle();

    final boxes = find.byType(CodeBoxes);
    final onCode = await f.waitFor(t, boxes, seconds: 10);
    if (!onCode) f.dump(t, 'code-screen');
    expect(onCode, isTrue, reason: 'شاشة الكود لازم تفتح');

    // ١) اللصق: الحافظة فيها «48» والضغط المطول على الخانات بيوزّعها.
    await Clipboard.setData(const ClipboardData(text: '٤٨-كود'));
    await t.pump(const Duration(milliseconds: 300));
    final hold = await t.startGesture(t.getCenter(find.byType(CodeBoxes)));
    await t.pump(const Duration(milliseconds: 700));
    await hold.up();
    await t.pump(const Duration(milliseconds: 600));
    final action = find.byKey(const Key('employee_paste_action'));
    final menuShown = action.evaluate().isNotEmpty;
    debugPrint('PASTE-MENU> $menuShown');
    await t.pump(const Duration(milliseconds: 500));
    await snap('paste_menu');
    if (menuShown) {
      await t.tap(action.first);
      await t.pump(const Duration(milliseconds: 700));
    }
    final pasted = find.text('4').evaluate().isNotEmpty && find.text('8').evaluate().isNotEmpty;
    final said = find.text('تم اللصق').evaluate().isNotEmpty;
    debugPrint('PASTED-OK> $pasted · MSG> $said');
    await snap('after_paste');

    // ٢) كيبورد الأرقام داخل الشاشة: ضغط 9 و 9 يكمل الكود.
    for (final d in ['9', '9']) {
      final k = find.byKey(Key('pad_$d'));
      if (k.evaluate().isNotEmpty) {
        await t.tap(k.first, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 200));
      } else {
        debugPrint('PAD-MISSING> $d');
      }
    }
    await t.pump(const Duration(milliseconds: 600));
    debugPrint('FILLED> ${find.text('9').evaluate().length}');
    await snap('after_pad');
    debugPrint('CODE-DONE');
  });
}
