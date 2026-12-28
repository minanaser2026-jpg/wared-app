import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wared/app.dart';
import 'package:wared/ui/screens/suppliers_screen.dart';

import 'golden_harness.dart';

void main() {
  // قاعدة البيانات (sqflite ffi) بتشتغل في عزلة حقيقية، فلازم كل حاجة بتلمسها
  // تتشغل جوه runAsync، وإلا الـfuture مايخلصش والاختبار يعلّق.
  testWidgets('إضافة مورد من الشاشة: بيتحفظ ويظهر في القائمة', (tester) async {
    late dynamic state;
    await tester.runAsync(() async {
      await GoldenHarness.loadFonts();
      final seeded = await GoldenHarness.seeded();
      state = seeded.$1;
    });

    await tester.runAsync(() async {
      // الشاشة لوحدها جوه AppScope: بناء التطبيق كله في الاختبار بيشغّل
      // خدمات مش موجودة في بيئة الاختبار (تحديث، فايربيز، شبكة).
      await tester.pumpWidget(AppScope(
        state: state,
        child: MaterialApp(
          theme: ThemeData(fontFamily: 'Rubik'),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: SuppliersScreen(),
          ),
        ),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();

    expect(find.text('لا موردين بعد'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('supplier_add')));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();

    await tester.runAsync(() async {
      await tester.enterText(find.byKey(const Key('supplier_name')), 'MawridAlban');
      await tester.enterText(find.byKey(const Key('supplier_phone')), '01001112223');
      await tester.enterText(find.byKey(const Key('supplier_opening')), '1.5');
      await tester.pump();
      await tester.tap(find.byKey(const Key('supplier_save')));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();

    // اتحفظ في القاعدة
    final rows = await tester.runAsync(() => state.db!.query('suppliers')) as List;
    expect(rows.length, 1, reason: 'المورد لازم يتكتب في القاعدة');
    expect(rows.single['name'], 'MawridAlban');
    expect(rows.single['opening_balance'], 150);

    // وظهر في القائمة
    expect(find.text('MawridAlban'), findsOneWidget);
    expect(find.text('لا موردين بعد'), findsNothing);
  });
}
