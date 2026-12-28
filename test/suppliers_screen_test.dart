import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wared/app.dart';
import 'package:wared/ui/screens/suppliers_screen.dart';

import 'golden_harness.dart';

void main() {
  testWidgets('إضافة مورد من الشاشة: بيتحفظ ويظهر في القائمة', (tester) async {
    await GoldenHarness.loadFonts();
    final (state, _, _) = await GoldenHarness.seeded();

    await tester.pumpWidget(WaredApp(state: state, home: const SuppliersScreen()));
    // مؤشر التحميل متحرك على طول، فبنستنى زمن ثابت بدل pumpAndSettle
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // البداية: مفيش موردين
    expect(find.text('لا موردين بعد'), findsOneWidget);

    // إضافة مورد برصيد افتتاحي ١٫٥٠
    await tester.tap(find.byKey(const Key('supplier_add')));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.enterText(find.byKey(const Key('supplier_name')), 'MawridAlban');
    await tester.enterText(find.byKey(const Key('supplier_phone')), '01001112223');
    await tester.enterText(find.byKey(const Key('supplier_opening')), '1.5');
    await tester.tap(find.byKey(const Key('supplier_save')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // اتحفظ في القاعدة
    final rows = await state.db!.query('suppliers');
    expect(rows.length, 1, reason: 'المورد لازم يتكتب في القاعدة');
    expect(rows.single['name'], 'MawridAlban');
    expect(rows.single['opening_balance'], 150);

    // وظهر في القائمة
    expect(find.text('MawridAlban'), findsOneWidget);
    expect(find.text('لا موردين بعد'), findsNothing);
  });
}
