import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wared/app.dart';
import 'package:wared/core/format.dart';
import 'package:wared/data/models.dart';
import 'package:wared/theme/theme.dart';
import 'package:wared/theme/tokens.dart';
import 'package:wared/ui/screens/employees_screen.dart';
import 'package:wared/ui/screens/reports_screen.dart';
import 'package:wared/ui/screens/suppliers_screen.dart';
import 'package:wared/ui/widgets.dart';

import 'golden_harness.dart';

/// معاينات الشاشات الجديدة: بترسم ويدجت التطبيق نفسه بمقاس موبايل كامل
/// (٤١٢×٩١٥) وتكتب الصور في build/previews.
/// الصور دي مرسومة من كود التطبيق — مش صور من جهاز.
final GlobalKey _shotKey = GlobalKey();

Future<void> _boot(WidgetTester tester, AppState state, Widget screen) async {
  tester.view.physicalSize = const Size(412 * 3, 915 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  state.store.themeMode = 'light';
  state.mode = ThemeMode.light;
  await tester.pumpWidget(RepaintBoundary(
    key: _shotKey,
    child: WaredApp(state: state, home: Scaffold(body: screen)),
  ));
  await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _grab(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 300));
  await expectLater(
    find.byKey(_shotKey),
    matchesGoldenFile('goldens/preview_$name.png'),
  );
  tester.takeException();
  // ignore: avoid_print
  print('PREVIEW $name');
}

Future<AppState> _seed() async {
  final (state, _, _) = await GoldenHarness.seeded();
  final r = state.repo;
  await r.saveSupplier(Supplier(name: 'شركة الأرز', phone: '01001112223', openingBalance: 250000));
  await r.saveSupplier(Supplier(name: 'مورد الزيوت', phone: '01112223334'));
  await r.saveSupplier(Supplier(name: 'مخزن السكر', phone: '01223334445', openingBalance: 90000));
  await r.savePurchase(
    Purchase(supplier: 'شركة الأرز', at: DateTime.now().subtract(const Duration(days: 2))),
    [PurchaseLine(itemId: null, name: 'أرز مصري 1 كجم', qty: 20, unitCost: 3400)],
  );
  await r.savePurchase(
    Purchase(supplier: 'مورد الزيوت', at: DateTime.now().subtract(const Duration(days: 1))),
    [PurchaseLine(itemId: null, name: 'زيت عافية 1 لتر', qty: 12, unitCost: 4000)],
  );
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('١ — الموردين', (tester) async {
    final state = (await tester.runAsync(() async {
      await GoldenHarness.loadFonts();
      return _seed();
    }))!;

    await _boot(tester, state, const SuppliersScreen());
    await _grab(tester, '1_suppliers_list');

    await tester.tap(find.byKey(const Key('supplier_add')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('مورد جديد'), findsOneWidget);
    await _grab(tester, '1_suppliers_add');

    tester.takeException();
    await tester.pump(const Duration(seconds: 3));
    tester.takeException();
  });

  testWidgets('٢ — الموظفين', (tester) async {
    final state = (await tester.runAsync(() async {
      await GoldenHarness.loadFonts();
      return _seed();
    }))!;

    await _boot(tester, state, const EmployeesScreen());
    await _grab(tester, '2_employees_list');

    await tester.tap(find.byType(WIconBtn).first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('موظف جديد'), findsOneWidget);
    await _grab(tester, '2_employees_add');
    await tester.tap(find.text('إلغاء').first);
    await tester.pump(const Duration(milliseconds: 300));
    tester.takeException();

    final all = (await tester.runAsync(() => state.repo.employees()))!;
    final emp = all.firstWhere((e) => e.role == 'manager', orElse: () => all.first);
    await tester.tap(find.text(emp.name).first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('صلاحيات'), findsWidgets);
    await _grab(tester, '2_employees_permissions');

    tester.takeException();
    await tester.pump(const Duration(seconds: 3));
    tester.takeException();
  });

  testWidgets('٣ — التقارير', (tester) async {
    final state = (await tester.runAsync(() async {
      await GoldenHarness.loadFonts();
      return _seed();
    }))!;

    await _boot(tester, state, const ReportsScreen());
    await _grab(tester, '3_reports_profit');

    final now = DateTime.now();
    final from = DateTime(now.year, now.month, 1);
    final to = DateTime(now.year, now.month + 1, 1);
    final sales = (await tester.runAsync(() => state.repo.rangeSales(from, to)))!;
    final profit = (await tester.runAsync(() => state.repo.rangeProfit(from, to)))!;
    final items = (await tester.runAsync(() => state.repo.items()))!;

    await _boot(tester, state, _MarginReport(sales: sales, profit: profit, from: from));
    await _grab(tester, '3_reports_margin');

    await _boot(tester, state, _StockReport(items: items));
    await _grab(tester, '3_reports_stock');

    tester.takeException();
    await tester.pump(const Duration(seconds: 3));
    tester.takeException();
  });
}

/// مقترح: تقرير الأرباح والهامش — نفس ويدجت التطبيق، وزيادة نسبة الهامش.
class _MarginReport extends StatelessWidget {
  final int sales;
  final int profit;
  final DateTime from;
  const _MarginReport({required this.sales, required this.profit, required this.from});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final cur = AppScope.of(context).profile.currencySymbol;
    final cost = sales - profit;
    final margin = sales == 0 ? 0.0 : (profit * 100 / sales);
    return ListView(
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8, bottom: 30),
      children: [
        WHeader(
          title: 'الأرباح والهامش',
          subtitle: 'من ${isoDate(from)} لحد النهارده',
          back: false,
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: WSeg(items: const ['اليوم', 'الأسبوع', 'الشهر'], index: 2, onChanged: (_) {}),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            Expanded(child: _stat(p, 'المبيعات', moneyMinor(sales), cur)),
            const SizedBox(width: 12),
            Expanded(child: _stat(p, 'تكلفة البضاعة', moneyMinor(cost), cur)),
          ]),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            Expanded(child: _stat(p, 'الربح', moneyMinor(profit), cur, accent: true)),
            const SizedBox(width: 12),
            Expanded(child: _stat(p, 'نسبة الهامش', '${margin.toStringAsFixed(1)}٪', '')),
          ]),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: WCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('الهامش لكل صنف', style: ts(14.5, 700, p.ink)),
                const SizedBox(height: 6),
                for (final r in const [
                  ['زيت عافية 1 لتر', '24.0٪', '٤٦٠٫٠٠'],
                  ['سكر 1 كجم', '18.9٪', '٩٨٠٫٠٠'],
                  ['شاي العروسة 250 جم', '18.2٪', '٣٣٠٫٠٠'],
                ]) ...[
                  const WDivider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(children: [
                      Expanded(child: Text(r[0], style: ts(13.5, 600, p.ink))),
                      Text(r[1], style: ts(13, 600, p.ink2)),
                      const SizedBox(width: 12),
                      Text(r[2], style: ts(13.5, 700, p.ink), textDirection: TextDirection.ltr),
                    ]),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _stat(Pal p, String label, String value, String cur, {bool accent = false}) {
    return WCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: ts(12, 600, p.ink3)),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(value,
                    style: ts(21, 700, accent ? p.ok : p.ink, spacing: -0.7),
                    textDirection: TextDirection.ltr,
                    overflow: TextOverflow.ellipsis),
              ),
              if (cur.isNotEmpty) ...[
                const SizedBox(width: 4),
                Text(cur, style: ts(12, 600, p.ink2)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// مقترح: تقرير المخزون — قيمة المخزون والأصناف اللي خلصت أو قربت تخلص.
class _StockReport extends StatelessWidget {
  final List<Item> items;
  const _StockReport({required this.items});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final cur = AppScope.of(context).profile.currencySymbol;
    var buyValue = 0;
    var sellValue = 0;
    var low = 0;
    var out = 0;
    for (final it in items) {
      buyValue += (it.buyPrice * it.stock).round();
      sellValue += (it.sellPrice * it.stock).round();
      if (it.stock <= 0) {
        out++;
      } else if (it.stock <= it.lowStock) {
        low++;
      }
    }
    final sorted = [...items]..sort((a, b) =>
        (b.buyPrice * b.stock).compareTo(a.buyPrice * a.stock));
    return ListView(
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8, bottom: 30),
      children: [
        WHeader(
          title: 'المخزون',
          subtitle: '${iso(items.length)} صنفًا · قيمة المخزون ${iso(moneyMinor(buyValue))} $cur',
          back: false,
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            Expanded(child: _stat(p, 'قيمة المخزون (شراء)', moneyMinor(buyValue), cur)),
            const SizedBox(width: 12),
            Expanded(child: _stat(p, 'قيمته لو اتباع', moneyMinor(sellValue), cur)),
          ]),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            Expanded(child: _stat(p, 'قرب يخلص', iso(low), 'صنف')),
            const SizedBox(width: 12),
            Expanded(child: _stat(p, 'خلص خالص', iso(out), 'صنف')),
          ]),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: WCard(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < sorted.length; i++) ...[
                  if (i > 0) const WDivider(),
                  SRow(
                    leading: WAvatar(sorted[i].name),
                    title: sorted[i].name,
                    subtitle: 'الكمية ${iso(qty(sorted[i].stock))} ${sorted[i].unit}',
                    trailing: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Money((sorted[i].buyPrice * sorted[i].stock).round(), currency: cur, size: 15),
                        const SizedBox(height: 5),
                        sorted[i].stock <= 0
                            ? const WPill('خلص', kind: PillKind.bad)
                            : sorted[i].stock <= sorted[i].lowStock
                                ? const WPill('قرب يخلص', kind: PillKind.warn)
                                : const WPill('متوفر', kind: PillKind.ok),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _stat(Pal p, String label, String value, String cur) {
    return WCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: ts(12, 600, p.ink3)),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(value,
                    style: ts(21, 700, p.ink, spacing: -0.7),
                    textDirection: TextDirection.ltr,
                    overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 4),
              Text(cur, style: ts(12, 600, p.ink2)),
            ],
          ),
        ],
      ),
    );
  }
}
