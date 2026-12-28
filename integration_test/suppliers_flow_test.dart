import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/app.dart';
import 'package:wared/ui/screens/suppliers_screen.dart';

/// إثبات حقيقي على الجهاز: بنفتح شاشة الموردين جوه التطبيق الحقيقي
/// (نفس قاعدة البيانات على الجهاز ونفس المزامنة)، بنضيف مورد من النافذة،
/// ونتأكد إنه اتسجل وظهر في القائمة. مفيش أي محاكاة لمس من برّه.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('إضافة مورد بتسجله وبتظهره في القائمة على الجهاز', (tester) async {
    try {
      await Firebase.initializeApp();
    } catch (_) {
      // من غير نت أو إعدادات: التطبيق بيكمل محلي
    }
    final state = AppState();
    await state.init();

    await tester.pumpWidget(WaredApp(state: state, home: const Scaffold(body: SuppliersScreen())));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }

    final name = 'مورد الإثبات';
    const phone = '01001112223';

    await tester.tap(find.byKey(const Key('supplier_add')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('مورد جديد'), findsOneWidget, reason: 'النافذة فتحت');

    await tester.enterText(find.byKey(const Key('supplier_name')), name);
    await tester.enterText(find.byKey(const Key('supplier_phone')), phone);
    await tester.enterText(find.byKey(const Key('supplier_opening')), '150');
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const Key('supplier_save')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }

    final rows = await state.repo.suppliers();
    final saved = rows.where((s) => s.name == name).toList();
    expect(saved.length, 1, reason: 'المورد اتسجل في قاعدة بيانات الجهاز');
    expect(saved.single.phone, phone);
    expect(saved.single.openingBalance, 15000);
    expect(find.text(name), findsOneWidget, reason: 'المورد ظهر في القائمة');

    final balances = await state.repo.supplierBalances();
    expect(balances[saved.single.id], 15000);

    // ignore: avoid_print
    print('SUPPLIER-SAVED-ON-DEVICE id=${saved.single.id} balance=${balances[saved.single.id]}');
    // الشاشة بتفضل مفتوحة شوية عشان تتاخد صورة منها من برّه.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  });
}
