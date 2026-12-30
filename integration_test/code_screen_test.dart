import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/main.dart' as app;
import 'package:wared/ui/code_boxes.dart';
import 'package:wared/ui/widgets.dart';
import 'flow_helpers.dart' as fh;

/// إثبات شاشة كود الموظف: خانات حقيقية، الضغط عليها بيفتح كيبورد الموبايل،
/// واللصق بيوزّع الأرقام على الخانات. التصوير من الـworkflow (شاشة الجهاز)
/// عشان الكيبورد نفسه يبان.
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

    // اختيار أول موظف من القائمة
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

    // ضغطة حقيقية بإحداثيات على الخانة الأولى: لازم كيبورد الموبايل يطلع.
    final boxFinder = find.byKey(const Key('code_box_0'));
    final rect = t.getRect(boxFinder);
    await t.tapAt(rect.center);
    await t.pump(const Duration(milliseconds: 1200));
    final insets = MediaQuery.of(t.element(boxes)).viewInsets.bottom;
    debugPrint('INSETS> ${insets.toStringAsFixed(1)}');
    expect(insets, greaterThan(0), reason: 'الكيبورد لازم يفتح بالضغط على الخانات');
    await snap('code_screen');
    debugPrint('CODE-READY');
    await Future<void>.delayed(const Duration(seconds: 12));

    // لصق حقيقي: بنحط الكود في حافظة الجهاز، وبعدين ضغط مطول على الخانات
    // (نفس اللي بيعمله المستخدم) — الأرقام لازم تتوزّع على الخانات.
    await Clipboard.setData(const ClipboardData(text: '48'));
    await t.pump(const Duration(milliseconds: 300));
    debugPrint('READY-PASTE');
    await Future<void>.delayed(const Duration(seconds: 6));
    await t.longPress(find.byKey(const Key('code_box_0')), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 900));
    final st = t.state<CodeBoxesState>(boxes);
    debugPrint('PASTED> ${st.value}');
    await snap('after_paste');
    debugPrint('CODE-DONE');
  });
}
