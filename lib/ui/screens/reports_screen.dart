import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/repo.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../nav_metrics.dart';
import '../widgets.dart';
import 'customers_screen.dart';
import 'tax_report_screen.dart';
import '../transition/plasma_transition.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  int period = 2;
  bool loading = true;
  int sales = 0, profit = 0, tax = 0;
  List<DaySeries> series = [];
  List<Map<String, Object?>> top = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  (DateTime, DateTime) get _range {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (period == 0) return (today, today.add(const Duration(days: 1)));
    if (period == 1) return (today.subtract(const Duration(days: 6)), today.add(const Duration(days: 1)));
    return (DateTime(now.year, now.month, 1), DateTime(now.year, now.month + 1, 1));
  }

  Future<void> _load() async {
    final r = AppScope.of(context).repo;
    final (from, to) = _range;
    final s = await r.rangeSales(from, to);
    final pr = await r.rangeProfit(from, to);
    final tx = await r.taxForPeriod(from, to);
    final se = await r.last7Days();
    final tp = await r.topItems(from, to);
    if (!mounted) return;
    setState(() {
      sales = s;
      profit = pr;
      tax = tx;
      series = se;
      top = tp;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final cur = app.profile.currencySymbol;
    final now = DateTime.now();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8,
          // شريط التنقل السفلي ٧٢ + هامشه ١٠ + شريط النظام + مساحة تنفّس.
          bottom: NavHeightScope.bottomPadding(context)),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('التقارير', style: ts(26, 700, p.ink, spacing: -0.6)),
                      const SizedBox(height: 4),
                      Text(monthLabel(now), style: ts(12.5, 500, p.ink3)),
                    ],
                  ),
                ),
                WIconBtn('groups', onPressed: () => Navigator.of(context)
                    .push(PlasmaRoute(builder: (_) => const CustomersScreen()))),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: WSeg(
              items: const ['اليوم', 'الأسبوع', 'الشهر'],
              index: period,
              onChanged: (i) {
                setState(() {
                  period = i;
                  loading = true;
                });
                _load();
              },
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(child: _statCard('المبيعات', sales, cur)),
                const SizedBox(width: 12),
                Expanded(child: _statCard('الربح', profit, cur)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: WCard(
              // مفتاح بيتغير مع الفترة: الكارت بيتبني من جديد مع كل تبديل،
              // فمفيش أي أثر من الفترة اللي قبلها بيفضل مرسوم فوق النص.
              key: ValueKey('sales_chart_$period'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                            period == 0
                                ? 'مبيعات اليوم'
                                : period == 1
                                    ? 'مبيعات آخر 7 أيام'
                                    : 'مبيعات الشهر',
                            style: ts(16, 600, p.ink),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ),
                      // «أعلى يوم» بيظهر بس لما يكون فيه مبيعات فعلًا، ومش بيزحم العنوان.
                      if (series.any((e) => e.sales > 0))
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(
                              'أعلى يوم ${iso(moneyMinor(series.map((e) => e.sales).reduce((a, b) => a > b ? a : b)))}',
                              style: ts(11.5, 600, p.ink3),
                              maxLines: 1),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (loading)
                    const SizedBox(height: 118, child: Center(child: CircularProgressIndicator()))
                  else if (series.every((e) => e.sales == 0))
                    SizedBox(
                      height: 118,
                      child: Center(
                        child: Text('لا مبيعات في هذه الفترة', style: ts(13, 500, p.ink3)),
                      ),
                    )
                  else
                    WBarChart(
                      values: series.map((e) => e.sales.toDouble()).toList(),
                      labels: series.map((e) => weekDayName(e.day)).toList(),
                      selected: series.length - 1,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: WCard(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Text('الأكثر مبيعًا', style: ts(16, 600, p.ink)),
                        const Spacer(),
                        Text('${iso('${top.length}')} أصناف', style: ts(11.5, 600, p.ink3)),
                      ],
                    ),
                  ),
                  if (top.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text('لا مبيعات في هذه الفترة', style: ts(13, 500, p.ink3)),
                    )
                  else
                    for (var i = 0; i < top.length; i++) ...[
                      const WDivider(),
                      SRow(
                        icon: 'trending_up',
                        iconKind: i == 0 ? PillKind.ok : PillKind.ne,
                        title: (top[i]['name'] ?? '') as String,
                        subtitle: 'الكمية ${iso(qty(((top[i]['qty'] ?? 0) as num).toDouble()))}',
                        trailing: Money(((top[i]['amount'] ?? 0) as num).toInt(), currency: cur, size: 15),
                      ),
                    ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: WCard(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Column(
                children: [
                  SRow(
                    icon: 'percent',
                    title: 'ضريبة القيمة المضافة',
                    subtitle: app.profile.vatLabel,
                    trailing: Money(tax, currency: cur, size: 15),
                    showChevron: true,
                    onTap: () => Navigator.of(context)
                        .push(PlasmaRoute(builder: (_) => const TaxReportScreen())),
                  ),
                  const WDivider(),
                  SRow(
                    icon: 'verified_user',
                    iconKind: PillKind.ne,
                    title: 'الجهة',
                    subtitle: app.profile.taxAuthority,
                    trailing: WPill(app.profile.name, kind: PillKind.ne),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard(String label, int amount, String cur) {
    final p = Pal.of(context);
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
                child: Text(iso(moneyMinor(amount)),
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
