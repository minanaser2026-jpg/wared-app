import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wared/theme/theme.dart';
import 'package:wared/ui/transition/plasma_transition.dart';

/// اختبارات انتقال الشاشات: المدة، البلازما وسط الانتقال وبعد ما يخلص،
/// وإن الدفع والرجوع شغالين زي الأول.
void main() {
  test('مدة الانتقال ٦٠٠–٦٥٠ مللي، والرجوع أقصر', () {
    final r = PlasmaRoute<void>(builder: (_) => const SizedBox());
    expect(r.transitionDuration, kPlasmaForward);
    expect(kPlasmaForward.inMilliseconds, inInclusiveRange(600, 650));
    expect(kPlasmaReverse.inMilliseconds, lessThan(kPlasmaForward.inMilliseconds));
    // نفس نوع المسار القديم بالحرف: سلوك الرجوع والـfullscreenDialog زي ما هو.
    expect(r, isA<MaterialPageRoute<void>>());
  });

  test('المفتاح الواحد شغال، وفيه حالة خفيفة للبيع', () {
    expect(kPlasmaMode, isNot(PlasmaMode.off));
    final light = PlasmaRoute<void>(light: true, builder: (_) => const SizedBox());
    expect(light.transitionDuration.inMilliseconds, inInclusiveRange(330, 370));
    expect(light.transitionDuration.inMilliseconds,
        lessThan(kPlasmaForward.inMilliseconds));
  });

  test('البلازما تطلع من صفر، تفضل خفيفة في النص الأول، وقمتها ٦٥٪', () {
    expect(plasmaBellForTest(0), 0);
    expect(plasmaBellForTest(1), 0);
    expect(plasmaBellForTest(0.2), lessThan(0.15));
    expect(plasmaBellForTest(0.65), closeTo(0.9, 0.001));
    expect(plasmaBellForTest(0.65), greaterThan(plasmaBellForTest(0.4)));
    expect(plasmaBellForTest(0.65), greaterThan(plasmaBellForTest(0.9)));
  });

  test('الحركة مقفولة في 1.0.26 — الشاشات تفتح زي 1.0.22', () {
    // الانتقال اتشال بطلب المستخدم بعد ما رفضه. الكود موجود ومقفول بمفتاح واحد.
    expect(plasmaMotionEnabled(), isFalse);
    expect(PlasmaRoute<void>(builder: (_) => const SizedBox()).transitionDuration,
        Duration.zero);
    expect(kPlasmaRisePx, lessThanOrEqualTo(20));
  });

  testWidgets('بعد الانتقال مفيش أي طبقة شفافة أو تضبيب على الشاشة', (tester) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      navigatorKey: nav,
      home: const Scaffold(body: Text('أول')),
    ));

    nav.currentState!.push(PlasmaRoute<void>(
      builder: (_) => const Scaffold(body: Text('تاني')),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('تاني'), findsOneWidget);
    expect(find.byType(ImageFiltered), findsNothing);
    final ops = tester.widgetList<Opacity>(find.byType(Opacity));
    expect(ops.every((o) => o.opacity == 1.0), isTrue);
  });

  testWidgets('الرجوع بيفضل شغال', (tester) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      navigatorKey: nav,
      home: const Scaffold(body: Text('أول')),
    ));
    nav.currentState!.push(PlasmaRoute<void>(
      builder: (_) => const Scaffold(body: Text('تاني')),
    ));
    await tester.pumpAndSettle();
    expect(find.text('تاني'), findsOneWidget);

    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('أول'), findsOneWidget);
    expect(find.byType(ImageFiltered), findsNothing);
  });
}
