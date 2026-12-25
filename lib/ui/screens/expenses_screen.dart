import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/reports_repo.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import 'expense_sheet.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});
  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  bool loading = true;
  int total = 0, lastMonth = 0;
  List<Expense> list = [];
  Map<String, int> byCat = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  (DateTime, DateTime) get _month {
    final now = DateTime.now();
    return (DateTime(now.year, now.month, 1), DateTime(now.year, now.month + 1, 1));
  }

  Future<void> _load() async {
    final r = AppScope.of(context).repo;
    final (from, to) = _month;
    final t = await r.expensesTotal(from, to);
    final lm = await r.lastMonthExpenses();
    final l = await r.expensesBetween(from, to);
    final c = await r.expensesByCategory(from, to);
    if (!mounted) return;
    setState(() {
      total = t;
      lastMonth = lm;
      list = l;
      byCat = c;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final cur = app.profile.currencySymbol;
    final diff = lastMonth == 0 ? null : ((total - lastMonth) / lastMonth * 100);
    final biggest = byCat.isEmpty ? null : byCat.entries.first;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              WHeader(
                title: 'المصاريف',
                subtitle: monthLabel(DateTime.now()),
                actions: [WIconBtn('add', onPressed: () async {
                  await showExpenseSheet(context);
                  _load();
                })],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: WCard(
                  radius: T.rHero,
                  gradient: p.heroGrad,
                  shadow: false,
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('مصاريف الشهر', style: ts(12.5, 600, T.heroDim)),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(iso(moneyMinor(total)),
                              style: ts(34, 700, Colors.white, spacing: -1.2),
                              textDirection: TextDirection.ltr),
                          const SizedBox(width: 6),
                          Text(cur, style: ts(14, 600, T.heroDim)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(height: 1, color: T.heroLine),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                Text(biggest == null ? '—' : biggest.key,
                                    style: ts(14, 600, Colors.white)),
                                const SizedBox(height: 4),
                                Text('أكبر بند', style: ts(11.5, 500, T.heroDim)),
                              ],
                            ),
                          ),
                          Container(width: 1, height: 30, color: T.heroLine),
                          Expanded(
                            child: Column(
                              children: [
                                Text(iso('${list.length}'),
                                    style: ts(15, 700, Colors.white),
                                    textDirection: TextDirection.ltr),
                                const SizedBox(height: 4),
                                Text('عدد المصاريف', style: ts(11.5, 500, T.heroDim)),
                              ],
                            ),
                          ),
                          Container(width: 1, height: 30, color: T.heroLine),
                          Expanded(
                            child: Column(
                              children: [
                                Text(diff == null ? '—' : iso(percent(diff.abs())),
                                    style: ts(15, 700, Colors.white),
                                    textDirection: TextDirection.ltr),
                                const SizedBox(height: 4),
                                Text(diff == null ? 'لا مقارنة' : 'مقارنة بالشهر الماضي',
                                    style: ts(11, 500, T.heroDim), textAlign: TextAlign.center),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (loading)
                const Padding(padding: EdgeInsets.all(30), child: LinearProgressIndicator(minHeight: 2))
              else if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: WCard(
                    child: WEmpty(
                      icon: 'payments',
                      title: 'لا مصاريف هذا الشهر',
                      body: 'سجّل أول مصروف لتتابع أين تذهب أموال المحل',
                      primaryLabel: 'تسجيل مصروف',
                      onPrimary: () async {
                        await showExpenseSheet(context);
                        _load();
                      },
                    ),
                  ),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Text('آخر المصاريف', style: ts(19, 600, p.ink)),
                      const Spacer(),
                      Text('${iso('${list.length}')} بندًا', style: ts(12, 600, p.ink3)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: WCard(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                    child: Column(
                      children: [
                        for (var i = 0; i < list.length; i++) ...[
                          if (i > 0) const WDivider(),
                          SRow(
                            icon: 'payments',
                            iconKind: PillKind.ne,
                            title: list[i].category,
                            subtitle: '${arDate(list[i].paidAt)}${list[i].note.isEmpty ? '' : ' · ${list[i].note}'}',
                            trailing: Money(list[i].amount, currency: cur, size: 15),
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('التوزيع', style: ts(16, 600, p.ink)),
                        const SizedBox(height: 14),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: Row(
                            children: [
                              for (var i = 0; i < byCat.length; i++)
                                Expanded(
                                  flex: ((byCat.values.elementAt(i) / (total == 0 ? 1 : total)) * 1000)
                                      .round()
                                      .clamp(1, 1000),
                                  child: Container(
                                    height: 10,
                                    margin: EdgeInsets.only(left: i == 0 ? 0 : 3),
                                    color: [
                                      p.acc,
                                      p.chart3,
                                      p.ok,
                                      p.warn,
                                    ][i % 4],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        for (var i = 0; i < byCat.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: [p.acc, p.chart3, p.ok, p.warn][i % 4],
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(byCat.keys.elementAt(i), style: ts(13, 500, p.ink2)),
                                const Spacer(),
                                Text(
                                  iso(percent(total == 0 ? 0 : byCat.values.elementAt(i) / total * 100)),
                                  style: ts(12.5, 600, p.ink3),
                                ),
                                const SizedBox(width: 10),
                                Money(byCat.values.elementAt(i), currency: cur, size: 13.5),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
