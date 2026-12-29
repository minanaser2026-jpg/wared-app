import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/main.dart' as app;
import 'flow_helpers.dart' as fh;

/// قياس زمن الإطارات أثناء الانتقال على المحاكي — من غير صور، عشان يخلص بسرعة
/// وميتعلّقش. بنقيس الانتقال الكامل (الرئيسية ← الإعدادات) والمسار الخفيف
/// (الرئيسية ← فاتورة جديدة) وبنطبع الأرقام في اللوج.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final f = fh.Flow('frames');

  testWidgets('زمن الإطارات', (t) async {
    final frames = <FrameTiming>[];
    SchedulerBinding.instance.addTimingsCallback(frames.addAll);

    app.main();
    await f.settle(t);
    var ok = await f.waitFor(t, find.byKey(const Key('btn_settings')), seconds: 40);
    if (!ok) {
      await f.goHome(t);
      ok = find.byKey(const Key('btn_settings')).evaluate().isNotEmpty;
    }
    debugPrint('FRAMES> home=$ok');
    expect(ok, isTrue, reason: 'الرئيسية لازم تكون جاهزة');

    void report(String tag) {
      if (frames.isEmpty) {
        debugPrint('FRAMES> $tag none');
        return;
      }
      final totals = frames.map((x) => x.totalSpan.inMicroseconds / 1000.0).toList()..sort();
      final build = frames.map((x) => x.buildDuration.inMicroseconds / 1000.0).toList()..sort();
      final avg = totals.reduce((a, b) => a + b) / totals.length;
      final p90 = totals[(totals.length * 0.9).floor().clamp(0, totals.length - 1)];
      final slow = totals.where((v) => v > 16.7).length;
      debugPrint('FRAMES> $tag count=${frames.length} '
          'avg=${avg.toStringAsFixed(1)}ms p90=${p90.toStringAsFixed(1)}ms '
          'max=${totals.last.toStringAsFixed(1)}ms buildMax=${build.last.toStringAsFixed(1)}ms '
          'over16=${slow}');
    }

    // ١) الانتقال الكامل: الرئيسية ← الإعدادات ثم رجوع
    for (var i = 1; i <= 2; i++) {
      frames.clear();
      await t.tap(find.byKey(const Key('btn_settings')), warnIfMissed: false);
      await t.pumpAndSettle();
      Navigator.of(t.element(find.byType(Scaffold).first)).pop();
      await t.pumpAndSettle();
      report('full_$i');
    }

    // ٢) المسار الخفيف: الرئيسية ← فاتورة جديدة ثم رجوع
    for (var i = 1; i <= 2; i++) {
      frames.clear();
      final n = find.text('فاتورة جديدة');
      if (n.evaluate().isNotEmpty) {
        await t.tap(n.first, warnIfMissed: false);
        await t.pumpAndSettle();
        Navigator.of(t.element(find.byType(Scaffold).first)).pop();
        await t.pumpAndSettle();
        report('light_$i');
      } else {
        debugPrint('FRAMES> light_$i no-button');
      }
    }

    SchedulerBinding.instance.removeTimingsCallback(onTimingsRef(frames));
    debugPrint('FRAMES-DONE');
  });
}

void Function(List<FrameTiming>) onTimingsRef(List<FrameTiming> sink) =>
    (List<FrameTiming> t) => sink.addAll(t);
