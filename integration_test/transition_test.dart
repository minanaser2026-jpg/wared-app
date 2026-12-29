import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/ui/screens/about_screen.dart';
import 'package:wared/ui/screens/settings_screen.dart';
import 'package:wared/main.dart' as app;
import 'package:wared/ui/transition/plasma_transition.dart';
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
    // الزمن هنا حقيقي: على الجهاز pump مش بيوقف الساعة، فالانتقال بيكمل
    // أثناء الصورة. عشان كده بناء الإثبات بيبطّأ المدة ١٠ مرات
    // (--dart-define=TRANSITION_MS=4200) وبنصوّر على فترات حقيقية.
    final step = (kTransitionMs / 7).round();
    final sw = Stopwatch()..start();
    for (var i = 1; i <= 7; i++) {
      final target = step * i;
      final wait = target - sw.elapsedMilliseconds;
      if (wait > 0) await Future<void>.delayed(Duration(milliseconds: wait));
      await snap('push_${target}ms');
    }
    await t.pumpAndSettle();
    await t.pumpAndSettle();
    await snap('settings_open');
    expect(find.byType(SettingsScreen), findsOneWidget,
        reason: 'شاشة الإعدادات لازم تكون مفتوحة');

    // ---- رجوع ----
    frames.clear();
    Navigator.of(t.element(find.byType(Scaffold).first)).pop();
    final sw2 = Stopwatch()..start();
    for (var i = 1; i <= 5; i++) {
      final target = (kTransitionMs * 0.72 / 5 * i).round();
      final wait = target - sw2.elapsedMilliseconds;
      if (wait > 0) await Future<void>.delayed(Duration(milliseconds: wait));
      await snap('pop_${target}ms');
    }
    await t.pumpAndSettle();
    await snap('back_home');
    expect(find.byKey(const Key('btn_settings')), findsOneWidget,
        reason: 'الرجوع لازم يرجّع الرئيسية');

    // ---- دفع تاني من جوّه الإعدادات (شاشة جوه شاشة) ----
    await t.tap(find.byKey(const Key('btn_settings')), warnIfMissed: false);
    await t.pumpAndSettle();
    try {
      await t.dragUntilVisible(find.byKey(const Key('settings_about')),
          find.byType(Scrollable).first, const Offset(0, -120),
          maxIteration: 12);
    } catch (e) {
      debugPrint('SCROLL> $e');
    }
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
