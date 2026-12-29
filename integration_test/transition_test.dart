import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/ui/screens/about_screen.dart';
import 'package:wared/ui/screens/settings_screen.dart';
import 'package:wared/main.dart' as app;
import 'flow_helpers.dart' as fh;

/// إثبات انتقال الشاشات على محاكي حقيقي: بنفتح التطبيق الحقيقي، بنضغط زرار
/// الإعدادات من الرئيسية، وبنصوّر الجهاز نفسه في لحظات محددة من الانتقال
/// (٠ / ٦٠ / ١٢٠ / ١٨٠ / ٢٤٠ / ٣٠٠ / ٣٦٠ / ٤٢٠ مللي)، وبعدها بنرجع.
/// وكمان بنسجل زمن كل إطار أثناء الانتقال عشان نشوف هل فيه تقطيع.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = fh.Flow('tr');
  var shot = 0;

  Future<void> snap(String name) async {
    shot++;
    final n = 'tr_${shot.toString().padLeft(2, '0')}_$name';
    try {
      await binding.takeScreenshot(n);
      debugPrint('SNAP> $n');
    } catch (e) {
      f.failures.add('صورة $n: $e');
      debugPrint('SNAP-FAIL> $n: $e');
    }
  }

  testWidgets('انتقال الشاشات على الجهاز', (t) async {
    final frames = <FrameTiming>[];
    void onTimings(List<FrameTiming> t) => frames.addAll(t);
    SchedulerBinding.instance.addTimingsCallback(onTimings);

    // التطبيق بيتشغّل ببناء WALK: بيزرع محل حقيقي في قاعدة البيانات، فبيفتح
    // على الرئيسية على طول من غير شاشات البداية.
    app.main();
    await f.settle(t);
    // صور الجهاز على أندرويد محتاجة تحويل سطح الرسم لصورة الأول.
    if (Platform.isAndroid) {
      try {
        await binding.convertFlutterSurfaceToImage();
      } catch (e) {
        debugPrint('SURFACE-FAIL> $e');
      }
    }
    var ready = await f.waitFor(t, find.byKey(const Key('btn_settings')), seconds: 40);
    if (!ready) {
      await snap('not_home');
      await f.goHome(t);
      ready = find.byKey(const Key('btn_settings')).evaluate().isNotEmpty;
    }
    if (!ready) f.dump(t, 'transition-not-home');
    expect(ready, isTrue, reason: 'الرئيسية لازم تكون جاهزة — الصور في الـartifact');
    await snap('home');

    // ---- دفع: الرئيسية ← الإعدادات ----
    frames.clear();
    await t.tap(find.byKey(const Key('btn_settings')), warnIfMissed: false);
    await t.pump();
    const marks = [0, 60, 120, 180, 240, 300, 360, 420];
    var elapsed = 0;
    for (final m in marks) {
      if (m > elapsed) {
        await t.pump(Duration(milliseconds: m - elapsed));
        elapsed = m;
      }
      await snap('push_${m}ms');
    }
    await t.pumpAndSettle();
    await snap('settings_open');
    expect(find.byType(SettingsScreen), findsOneWidget,
        reason: 'شاشة الإعدادات لازم تكون مفتوحة');

    // ---- رجوع ----
    frames.clear();
    Navigator.of(t.element(find.byType(Scaffold).first)).pop();
    await t.pump();
    elapsed = 0;
    for (final m in const [0, 60, 120, 180, 240, 300]) {
      if (m > elapsed) {
        await t.pump(Duration(milliseconds: m - elapsed));
        elapsed = m;
      }
      await snap('pop_${m}ms');
    }
    await t.pumpAndSettle();
    await snap('back_home');
    expect(find.byKey(const Key('btn_settings')), findsOneWidget,
        reason: 'الرجوع لازم يرجّع الرئيسية');

    // ---- دفع تاني من جوّه الإعدادات (شاشة جوه شاشة) ----
    await t.tap(find.byKey(const Key('btn_settings')), warnIfMissed: false);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('settings_about')), warnIfMissed: false);
    await t.pump();
    await t.pump(const Duration(milliseconds: 160));
    await snap('push_about_160ms');
    await t.pumpAndSettle();
    expect(find.byType(AboutScreen), findsOneWidget);
    await snap('about_open');
    Navigator.of(t.element(find.byType(Scaffold).first)).pop();
    await t.pumpAndSettle();
    await snap('about_back');

    SchedulerBinding.instance.removeTimingsCallback(onTimings);

    // زمن الإطارات: بنطبع المتوسط وأبطأ إطار. المحاكي بيعمل رندر بالبرمجيات،
    // فالأرقام هنا أسوأ من موبايل حقيقي — بنقولها زي ما هي.
    if (frames.isNotEmpty) {
      final totals = frames
          .map((x) => x.totalSpan.inMicroseconds / 1000.0)
          .toList()
        ..sort();
      final avg = totals.reduce((a, b) => a + b) / totals.length;
      final p90 = totals[(totals.length * 0.9).floor().clamp(0, totals.length - 1)];
      debugPrint('FRAMES> count=${frames.length} avg=${avg.toStringAsFixed(1)}ms '
          'p90=${p90.toStringAsFixed(1)}ms max=${totals.last.toStringAsFixed(1)}ms');
    } else {
      debugPrint('FRAMES> none');
    }
    debugPrint('TRANSITION-DONE failures=${f.failures.length} ${f.failures.join(" | ")}');
  });
}
