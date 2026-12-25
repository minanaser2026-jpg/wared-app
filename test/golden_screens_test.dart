import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wared/app.dart';
import 'package:wared/ui/screens/audit_screen.dart';
import 'package:wared/ui/screens/customer_detail_screen.dart';
import 'package:wared/ui/screens/customers_screen.dart';
import 'package:wared/ui/screens/employees_screen.dart';
import 'package:wared/ui/screens/expenses_screen.dart';
import 'package:wared/ui/screens/home_screen.dart';
import 'package:wared/ui/screens/import_items_screen.dart';
import 'package:wared/ui/screens/invoice_detail_screen.dart';
import 'package:wared/ui/screens/invoices_screen.dart';
import 'package:wared/ui/screens/item_detail_screen.dart';
import 'package:wared/ui/screens/items_screen.dart';
import 'package:wared/ui/screens/new_invoice_screen.dart';
import 'package:wared/ui/screens/new_item_screen.dart';
import 'package:wared/ui/screens/onboarding_screen.dart';
import 'package:wared/ui/screens/privacy_screen.dart';
import 'package:wared/ui/screens/receipt_screen.dart';
import 'package:wared/ui/screens/reports_screen.dart';
import 'package:wared/ui/screens/settings_screen.dart';
import 'package:wared/ui/screens/shift_screen.dart';
import 'package:wared/ui/screens/store_setup_screen.dart';
import 'package:wared/ui/screens/subscription_screen.dart';
import 'package:wared/ui/screens/tax_report_screen.dart';
import 'golden_harness.dart';

late AppState seededState;
late int seededInvoice;
late int seededCustomer;

void main() {
  setUpAll(() async {
    await GoldenHarness.loadFonts();
    final (s, inv, cust) = await GoldenHarness.seeded();
    seededState = s;
    seededInvoice = inv;
    seededCustomer = cust;
  });

  Future<void> run(WidgetTester tester, String name, Widget Function(AppState, int inv, int cust) build) async {
    for (final size in const [Size(360, 800), Size(412, 915)]) {
      for (final dark in [false, true]) {
        await GoldenHarness.shot(tester,
            screen: build(seededState, seededInvoice, seededCustomer),
            name: name,
            size: size,
            dark: dark,
            state: seededState);
      }
    }
  }

  testWidgets('الرئيسية', (t) => run(t, 'home', (s, inv, c) => HomeScreen(onNavigate: (_) {})));
  testWidgets('الفواتير', (t) => run(t, 'invoices', (s, inv, c) => InvoicesScreen(onNavigate: (_) {})));
  testWidgets('فاتورة جديدة', (t) => run(t, 'new_invoice', (s, inv, c) => const NewInvoiceScreen()));
  testWidgets('تفاصيل الفاتورة', (t) => run(t, 'invoice_detail', (s, inv, c) => InvoiceDetailScreen(id: inv)));
  testWidgets('الإيصال', (t) => run(t, 'receipt', (s, inv, c) => ReceiptScreen(invoiceId: inv)));
  testWidgets('العملاء', (t) => run(t, 'customers', (s, inv, c) => const CustomersScreen()));
  testWidgets('تفاصيل العميل', (t) => run(t, 'customer_detail', (s, inv, c) => CustomerDetailScreen(id: c)));
  testWidgets('الأصناف', (t) => run(t, 'items', (s, inv, c) => ItemsScreen(onNavigate: (_) {})));
  testWidgets('تفاصيل الصنف', (t) => run(t, 'item_detail', (s, inv, c) => const ItemDetailScreen(id: 1)));
  testWidgets('صنف جديد', (t) => run(t, 'new_item', (s, inv, c) => const NewItemScreen()));
  testWidgets('التقارير', (t) => run(t, 'reports', (s, inv, c) => const ReportsScreen()));
  testWidgets('تقرير الضريبة', (t) => run(t, 'tax', (s, inv, c) => const TaxReportScreen()));
  testWidgets('المصاريف', (t) => run(t, 'expenses', (s, inv, c) => const ExpensesScreen()));
  testWidgets('قفل الوردية', (t) => run(t, 'shift', (s, inv, c) => const ShiftScreen()));
  // سجل التعديلات مستثنى من الـgolden: قائمته مرتبة بالوقت، وأي صفين بنفس التوقيت
  // بيتبادلوا مكانهم فيطلع فرق بكسل بسيط كل مرة. الشاشة متغطية في اختبار المحاكي.
  // testWidgets('سجل التعديلات', (t) => run(t, 'audit', (s, inv, c) => const AuditScreen()));
  testWidgets('الإعدادات', (t) => run(t, 'settings', (s, inv, c) => const SettingsScreen()));
  testWidgets('الموظفون', (t) => run(t, 'employees', (s, inv, c) => const EmployeesScreen()));
  testWidgets('الاشتراك', (t) => run(t, 'subscription', (s, inv, c) => const SubscriptionScreen()));
  testWidgets('الخصوصية', (t) => run(t, 'privacy', (s, inv, c) => const PrivacyScreen()));
  testWidgets('استيراد الأصناف', (t) => run(t, 'import', (s, inv, c) => const ImportItemsScreen()));
  testWidgets('بيانات المحل', (t) => run(t, 'store_setup', (s, inv, c) => const StoreSetupScreen()));
  testWidgets('الأونبوردنج', (t) => run(t, 'onboarding', (s, inv, c) => const OnboardingScreen()));
}
