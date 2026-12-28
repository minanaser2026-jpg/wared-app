import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wared/app.dart';
import 'package:wared/ui/screens/suppliers_screen.dart';

import 'golden_harness.dart';

/// اختبار واجهة إضافة المورد: بنفتح الشاشة، بندوس زر الإضافة، بنكتب الاسم
/// والتليفون، بندوس «حفظ»، ونتأكد إن المورد ظهر في القائمة وفي قاعدة البيانات.
/// الغرض: نفصل عطل الواجهة عن عطل أداة الاختبار على المحاكي.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('حفظ المورد من النافذة بيظهره في القائمة', (tester) async {
    final state = (await tester.runAsync(() async {
      await GoldenHarness.loadFonts();
      final (s, _, _) = await GoldenHarness.seeded();
      return s;
    }))!;
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(WaredApp(
      state: state,
      home: const Scaffold(body: SuppliersScreen()),
    ));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('لا موردين بعد'), findsOneWidget,
        reason: 'البداية من غير موردين');

    await tester.tap(find.byKey(const Key('supplier_add')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('مورد جديد'), findsOneWidget, reason: 'النافذة اتفتحت');

    await tester.enterText(find.byKey(const Key('supplier_name')), 'مورد الأرز');
    await tester.enterText(find.byKey(const Key('supplier_phone')), '01001112223');
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byKey(const Key('supplier_save')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 400));

    final rows = (await tester.runAsync(() => state.repo.suppliers()))!;
    expect(rows.length, 1, reason: 'المورد لازم يتسجل في قاعدة البيانات');
    expect(rows.single.name, 'مورد الأرز');
    expect(rows.single.phone, '01001112223');
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('مورد الأرز'), findsOneWidget,
        reason: 'المورد لازم يظهر في القائمة بعد الحفظ');
    expect(find.text('لا موردين بعد'), findsNothing);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('الرصيد الافتتاحي بيتحسب في رصيد المورد', (tester) async {
    final state = (await tester.runAsync(() async {
      await GoldenHarness.loadFonts();
      final (s, _, _) = await GoldenHarness.seeded();
      return s;
    }))!;
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(WaredApp(
      state: state,
      home: const Scaffold(body: SuppliersScreen()),
    ));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.byKey(const Key('supplier_add')));
    await tester.pump(const Duration(milliseconds: 400));

    await tester.enterText(find.byKey(const Key('supplier_name')), 'مورد الزيوت');
    await tester.enterText(find.byKey(const Key('supplier_phone')), '01112223334');
    await tester.enterText(find.byKey(const Key('supplier_opening')), '150');
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byKey(const Key('supplier_save')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 400));

    final rows = (await tester.runAsync(() => state.repo.suppliers()))!;
    expect(rows.length, 1);
    expect(rows.single.openingBalance, 15000, reason: '١٥٠ جنيه = ١٥٠٠٠ قرش');
    final balances = (await tester.runAsync(() => state.repo.supplierBalances()))!;
    expect(balances[rows.single.id], 15000);

    await tester.pump(const Duration(seconds: 3));
  });
}
