import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wared/theme/theme.dart';
import 'package:wared/ui/transition/plasma_transition.dart';

/// اختبارات انتقال الشاشات: المدة، البلازما وسط الانتقال وبعد ما يخلص،
/// وإن الدفع والرجوع شغالين زي الأول.
void main() {
  test('مدة الانتقال بين ٣٨٠ و٤٥٠ مللي، والرجوع أقصر', () {
    final r = PlasmaRoute<void>(builder: (_) => const SizedBox());
    expect(r.transitionDuration, kPlasmaForward);
    expect(kPlasmaForward.inMilliseconds, inInclusiveRange(380, 450));
    expect(kPlasmaReverse.inMilliseconds, lessThan(kPlasmaForward.inMilliseconds));
    // نفس نوع المسار القديم بالحرف: سلوك الرجوع والـfullscreenDialog زي ما هو.
    expect(r, isA<MaterialPageRoute<void>>());
  });

  test('المفتاح الواحد شغال، وفيه حالة خفيفة للبيع', () {
    expect(kPlasmaMode, isNot(PlasmaMode.off));
    final light = PlasmaRoute<void>(light: true, builder: (_) => const SizedBox());
    expect(light.transitionDuration.inMilliseconds, inInclusiveRange(220, 260));
    expect(light.transitionDuration.inMilliseconds,
        lessThan(kPlasmaForward.inMilliseconds));
  });

  testWidgets('وسط الانتقال فيه بلازما وتضبيب، وبعد ما يخلص مفيش أي طبقة زيادة',
      (tester) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      navigatorKey: nav,
      home: const Scaffold(body: Text('أول')),
    ));

    nav.currentState!.push(PlasmaRoute<void>(
      builder: (_) => const Scaffold(body: Text('تاني')),
    ));
    await tester.pump(); // أول إطار
    await tester.pump(const Duration(milliseconds: 140));

    // وسط الانتقال: الشاشتين موجودة، وفي تضبيب على الشاشة اللي بتتغطى.
    expect(find.byType(ImageFiltered), findsWidgets);
    expect(find.text('تاني'), findsWidgets);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    // بعد الانتقال: الشاشة الجديدة بس، من غير بلازما ولا تضبيب ولا شفافية.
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
